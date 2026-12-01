import PostHog
import SwiftUI

/// A flexible view to display a list of users.
struct UserListView: View {
  private var userListVariant: UserListVariantEnum
  private var postId: Int?
  @State private var viewModel: UserListViewModel
  @State private var isPresentingUserSearch: Bool = false

  init(
    identifier: Int,
    userListVariant: UserListVariantEnum,
    postId: Int? = nil
  ) {
    _viewModel = State(
      wrappedValue: UserListViewModel(
        identifier: identifier,
        userListVariant: userListVariant
      )
    )
    self.userListVariant = userListVariant
    self.postId = postId
  }

  init(
    viewModel: UserListViewModel,
    userListVariant: UserListVariantEnum,
    postId: Int? = nil
  ) {
    _viewModel = State(wrappedValue: viewModel)
    self.userListVariant = userListVariant
    self.postId = postId
  }

  var body: some View {
    ScrollView {
      LazyVStack {
        if case .loaded(let users) = viewModel.state, !users.isEmpty {
          userList(users: users)
        }
      }
      #if os(macOS)
        .frame(maxWidth: 600)
        .frame(maxWidth: .infinity)
      #endif
    }
    .modify {
      if #available(iOS 26, macOS 26, *) {
        $0.scrollEdgeEffectStyle(.hard, for: .top)
      }
    }
    .refreshable {
      await Task {
        await viewModel.loadUsers(reset: true)
      }.value

      NotificationCenter.default.post(name: .userDidRefreshFeed, object: nil)
    }
    .overlay {
      switch viewModel.state {
      case .idle, .loading:
        ProgressView()
          #if os(macOS)
            .controlSize(.small)
          #endif
      case .loaded(let array):
        if array.isEmpty {
          noUsersView
        }
      case .failed(let error):
        ErrorScreen(
          errorString: error.localizedDescription,
          source: "UserListView",
          onRetry: { await viewModel.loadUsers(reset: true) }
        )
      }
    }
    .task {
      if case .idle = viewModel.state {
        await viewModel.loadUsers(reset: true)
      }
    }
    .pageTitle(userListVariant.title)
    .frame(maxWidth: .infinity, maxHeight: .infinity)
    .toolbar {
      if userListVariant == .friends {
        #if os(iOS)
          ToolbarItem(placement: .topBarTrailing) {
            Button("Add Friend", systemImage: "plus") {
              isPresentingUserSearch = true
            }
            .buttonStyle(.borderedProminent)
          }
        #else
          ToolbarItem(placement: .primaryAction) {
            Button("Add Friend", systemImage: "plus") {
              isPresentingUserSearch = true
            }
            .buttonStyle(.borderedProminent)
          }
        #endif
      }
    }
    .modify {
      if #available(iOS 26, macOS 26, *) {
        $0.safeAreaBar(edge: .bottom) {
          if let postId {
            NavigationLink(value: Route.post(id: postId)) {
              Label("Go to post", systemImage: "arrow.up.right.square")
                .font(SFont.sized(to: .body, weight: .bold))
            }
            .buttonStyle(.glass)
            .padding()
          }
        }
      } else {
        $0.safeAreaInset(edge: .bottom) {
          if let postId {
            NavigationLink(value: Route.post(id: postId)) {
              Label("Go to post", systemImage: "arrow.up.right.square")
            }
            .buttonStyle(.bordered)
            .padding()
          }
        }
      }
    }
    .sheet(isPresented: $isPresentingUserSearch) {
      NavigationStack {
        SearchView(onUserSelected: { selectedUser in
          // don't allow adding self
          guard selectedUser.userId != viewModel.identifier else { return }
          isPresentingUserSearch = false
          Task {
            await viewModel.addFriend(publicUser: selectedUser)
          }
        })
        .toolbar {
          ToolbarItem(placement: .cancellationAction) {
            if #available(iOS 26, macOS 26, *) {
              Button(role: .close) {
                isPresentingUserSearch = false
              }
            } else {
              Button("Cancel") {
                isPresentingUserSearch = false
              }
            }
          }
        }
      }
    }
    .alert(
      "Error",
      isPresented: .init(
        get: { viewModel.errorMessage != nil },
        set: { if !$0 { viewModel.clearError() } }
      )
    ) {
      Button("OK") {
        viewModel.clearError()
      }
    } message: {
      Text(viewModel.errorMessage ?? "")
    }
  }

  private var noUsersView: some View {
    VStack {
      Image("snail-hiding")
        .resizable()
        .aspectRatio(contentMode: .fit)
        .frame(width: 200, height: 200)

      Text("There's nobody here")
        .font(SFont.sized(to: .title2, weight: .bold))
    }
  }

  @ViewBuilder
  private func userList(
    users: [UserDTO]
  )
    -> some View
  {
    ForEach(users) { user in
      UserRowView(
        user: user,
        variant: userListVariant,
        onFollowToggle: { user in
          await viewModel.toggleFollow(for: user)
        },
        onRemove: { user in
          await viewModel.removeFriend(user: user)
        }
      )
      .onAppear {
        if user.id == users.last?.id {
          Task {
            await viewModel.loadUsers()
          }
        }
      }

      if user.userId != users.last?.userId {
        Divider()
          .padding(.leading, 16)
      }
    }

    if viewModel.hasMoreToFetch {
      ProgressView()
        .padding()
        .frame(maxWidth: .infinity, alignment: .center)
    }
  }
}

struct UserRowView: View {
  let user: UserDTO
  let variant: UserListVariantEnum
  let onFollowToggle: (UserDTO) async -> Void
  let onRemove: (UserDTO) async -> Void
  @State private var isLoading = false

  init(
    user: UserDTO,
    variant: UserListVariantEnum,
    onFollowToggle: @escaping (UserDTO) async -> Void,
    onRemove: @escaping (UserDTO) async -> Void
  ) {
    self.user = user
    self.variant = variant
    self.onFollowToggle = onFollowToggle
    self.onRemove = onRemove
  }

  var body: some View {
    HStack(spacing: 8) {
      ProfileDisplayNameView(
        user: PublicUser(from: user),
        alignVertically: false
      )
      Spacer()
      if variant == .friends {
        removeButton
      } else if variant != .notification {
        InlineFollowButtonView(
          isLoading: $isLoading,
          user: user,
          onFollowToggle: onFollowToggle
        )
      }
    }
    .padding(.horizontal, 16)
    .padding(.vertical, 12)
    // TODO: this is bad, doesn't allow tapping actual text. why did i even do this in the first place?
    .background(
      NavigationLink(
        value: Route.profile(id: String(user.id), username: user.username)
      ) {
        Color.clear
          .contentShape(Rectangle())
      }
      .buttonStyle(.plain)
    )
  }

  private var removeButton: some View {
    Button(action: {
      guard !isLoading else { return }
      Task {
        isLoading = true
        await onRemove(user)
        isLoading = false
      }
    }) {
      if isLoading {
        ProgressView()
          .scaleEffect(0.8)
      } else {
        Text("Remove")
          .font(.caption)
          .fontWeight(.medium)
      }
    }
    .frame(width: 70)
    .padding(.vertical, 6)
    .background(Color.red.opacity(0.15).gradient)
    .foregroundStyle(.red)
    .clipShape(RoundedRectangle(cornerRadius: 6))
    .buttonStyle(.plain)
    .disabled(isLoading)
  }
}

#Preview {
  let viewModel = UserListViewModel(
    identifier: 1,
    userListVariant: .following,
    profileService: MockProfileService()
  )

  NavigationStack {
    UserListView(
      viewModel: viewModel,
      userListVariant: .notification,
      postId: 5
    )
  }
}
