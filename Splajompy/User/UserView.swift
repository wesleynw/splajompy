import PostHog
import SwiftData
import SwiftUI

struct UserView: View {
  let username: String
  let userId: Int
  let isProfileTab: Bool

  @Query var userModel: [User]

  @State private var isPresentingProfileEditor: Bool = false
  @State private var error: String?
  @State private var isNameScrolledAway: Bool = false

  @State private var viewModel: ViewModel
  @Environment(AuthManager.self) private var authManager
  @Environment(\.modelContext) private var context

  private var isProfileSelf: Bool {
    authManager.currentUser?.userId == self.userId
  }

  init(
    userId: Int,
    username: String,
    isProfileTab: Bool = false,
    viewModel: ViewModel? = nil
  ) {
    self.userId = userId
    self.username = username
    self.isProfileTab = isProfileTab
    _viewModel = State(wrappedValue: viewModel ?? ViewModel(userId: userId))
    _userModel = Query(filter: User.predicate(userId: userId))
  }

  var body: some View {
    ScrollViewReader { proxy in  // TODO: refactor to .scrollPosition when dropping ios 17
      ScrollView {
        if let user = self.userModel.first {
          profile(user: user, feedState: viewModel.feedState, proxy: proxy)
        }
      }
      .frame(maxWidth: .infinity, maxHeight: .infinity)
      .overlay {
        if userModel.isEmpty {
          if let error {
            ErrorScreen(
              errorString: error,
              source: "UserView",
              onRetry: {
                await viewModel.loadProfileAndPosts(reset: false)
              }
            )
          } else {
            ProgressView()
              #if os(macOS)
                .controlSize(.small)
              #endif
          }
        } else {
          EmptyView()
        }
      }
      .refreshable {
        await self.loadProfile()
        await Task {
          await viewModel.loadProfileAndPosts()
        }.value

        NotificationCenter.default.post(name: .userDidRefreshFeed, object: nil)
      }
    }
    .pageTitle(
      "@" + self.username,
      placement: .leading,
      font: isProfileTab
        ? SFont.title : SFont.sized(to: .headline, weight: .prominent),
      isVisible: isNameScrolledAway || isProfileTab
    )
    .toolbar {
      if !isProfileSelf {
        profileActionsToolbar()
      }
    }
    .task(id: userId) {
      await self.loadProfile()
      await Task {
        await viewModel.loadProfileAndPosts()
      }.value
    }
    .sheet(isPresented: $isPresentingProfileEditor) {
      if let user = userModel.first {
        UserEditorView(user: user)
          .postHogScreenView()
          .interactiveDismissDisabled()
      }
    }
  }

  @ToolbarContentBuilder
  private func profileActionsToolbar() -> some ToolbarContent {
    #if os(macOS)
      ToolbarItem {
        Spacer()
      }
    #endif

    ToolbarItem {
      if let user = userModel.first {
        ProfileActionsMenu(user: user)
      } else {
        Menu {
          EmptyView()
        } label: {
          Image(systemName: "ellipsis.circle")
        }
        .disabled(true)
      }
    }
  }

  private func profile(
    user: User,
    feedState: FeedState,
    proxy: ScrollViewProxy
  )
    -> some View
  {
    VStack(spacing: 0) {
      profileHeader(user: user)

      LazyVStack(spacing: 0) {
        switch feedState {
        case .idle, .loading, .caughtUp:
          ProgressView()
            .padding(.top)
        case .loaded:
          if viewModel.posts.isEmpty {
            if viewModel.canLoadMorePosts {
              ProgressView()
                .padding(.top)
                .onAppear { viewModel.loadMorePosts() }
            } else {
              emptyMessage
            }
          } else {
            postsContent(posts: viewModel.posts, scrollProxy: proxy)
          }
        case .failed(let error):
          ErrorScreen(
            errorString: error.localizedDescription,
            source: "UserView",
            onRetry: { await viewModel.loadPosts(reset: true) }
          )
        }
      }
    }
    .animation(.default, value: viewModel.posts.map(\.id))
    #if os(macOS)
      .frame(maxWidth: 600)
      .frame(maxWidth: .infinity)
    #endif
  }

  @ViewBuilder
  private func postsContent(
    posts: [Post],
    scrollProxy: ScrollViewProxy
  )
    -> some View
  {
    ForEach(Array(posts.enumerated()), id: \.element.id) {
      index,
      post in
      PostView(
        post: post,
        showAuthor: false,
        onPostPinned: {
          viewModel.pinPost(post)
          DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
            withAnimation {
              scrollProxy.scrollTo(post.id, anchor: .top)
            }
          }
        },
        onPostUnpinned: {
          viewModel.unpinPost(post)
        }
      )
      .id(post.id)
      .geometryGroup()
      .onAppear {
        viewModel.handlePostAppear(at: index, totalCount: posts.count)
      }
    }

    if viewModel.canLoadMorePosts {
      ProgressView()
        #if os(macOS)
          .controlSize(.small)
        #endif
        .padding()
        .frame(maxWidth: .infinity, alignment: .center)
    }
  }

  private func profileHeader(user: User) -> some View {
    VStack(alignment: .leading, spacing: 16) {
      ProfileDisplayNameView(
        user: user,
        largeTitle: true,
        showUsername: !isProfileTab
      )
      .minimumScaleFactor(0.7)
      .onGeometryChange(for: Bool.self) {
        $0.frame(in: .scrollView).maxY < 0
      } action: {
        isNameScrolledAway = $0
      }

      if !user.bio.isEmpty {
        Text(.init(user.bio))
          .font(.body)
          .fixedSize(horizontal: false, vertical: true)
      }

      if !isProfileTab && !isProfileSelf && user.isMuting {
        MutedIndicationView()
      }

      if !isProfileSelf {
        RelationshipIndicator(user: user)
      }

      if !isProfileSelf {
        if !user.isBlocking {
          FollowButtonView(user: user)
        } else {
          UnblockButtonView(user: user)
        }
      } else if isProfileTab && isProfileSelf {
        HStack(spacing: 12) {
          Button(action: { isPresentingProfileEditor = true }) {
            Text("Edit Profile")
              .font(SFont.sized(to: .title3, weight: .bold))
              .frame(maxWidth: .infinity)
          }
          #if os(macOS)
            .controlSize(.large)
          #endif
          .modify {
            if #available(iOS 26, macOS 26, *) {
              $0.buttonStyle(.glass)
            } else {
              $0.buttonStyle(.bordered)
            }
          }

          NavigationLink(value: Route.followingList(userId: userId)) {
            Text("Following")
              .font(SFont.sized(to: .title3, weight: .bold))
              .frame(maxWidth: .infinity)
          }
          #if os(macOS)
            .controlSize(.large)
          #endif
          .modify {
            if #available(iOS 26, macOS 26, *) {
              $0.buttonStyle(.glass)
            } else {
              $0.buttonStyle(.bordered)
            }
          }
        }

      }
    }
    .frame(maxWidth: .infinity, alignment: .leading)
    .padding()
  }

  private var emptyMessage: some View {
    Text(isProfileSelf ? "Your posts will show up here." : "No posts here.")
      .font(SFont.sized(to: .title2, weight: .bold))
      .frame(maxWidth: .infinity, alignment: .center)
      .padding(.top, 50)
  }

  private func loadProfile() async {
    let result = await UserStore.getProfile(userId: self.userId)

    switch result {
    case .success(let userDTO):
      let user = User(from: userDTO)
      context.insert(user)
    case .failure(ProfileRepositoryError.notFound):
      let targetUserId = self.userId
      try? context.delete(
        model: User.self,
        where: #Predicate { item in item.id == targetUserId }
      )
      self.error = ProfileRepositoryError.notFound.localizedDescription
    case .failure(let error):
      self.error = error.localizedDescription
    }
  }
}

#Preview {
  let postCache = PostCache(postService: MockPostService())

  NavigationStack {
    UserView(
      userId: 1,
      username: "wesley",
      isProfileTab: true,
      viewModel: UserView.ViewModel(
        userId: 1,
        postCache: postCache,
        profileService: MockProfileService()
      )
    )
    .environment(AuthManager())
    .environment(postCache)
  }
}
