import PostHog
import SwiftData
import SwiftUI

struct UserView: View {
  let username: String
  let userId: Int
  let isProfileTab: Bool

  @Query var userModel: [User]
  @Query var postModel: [OrderedPostList]

  @State private var isPresentingProfileEditor: Bool = false
  @State private var canLoadMore: Bool = false
  @State private var cursor: Date?
  @State private var isLoadingProfile: Bool = true
  @State private var isLoadingPosts: Bool = true
  @State private var error: String?

  @Environment(AuthManager.self) private var authManager
  @Environment(\.modelContext) private var context

  private var isProfileSelf: Bool {
    authManager.currentUser?.userId == self.userId
  }

  init(
    userId: Int,
    username: String,
    isProfileTab: Bool = false,
  ) {
    self.userId = userId
    self.username = username
    self.isProfileTab = isProfileTab
    _userModel = Query(filter: User.predicate(userId: userId))
    _postModel = Query(
      filter: OrderedPostList.predicate(listType: .user(userId))
    )
  }

  var body: some View {
    ScrollViewReader { proxy in  // TODO: refactor to .scrollPosition when dropping ios 17
      ScrollView {
        if let user = self.userModel.first {
          profile(user: user, proxy: proxy)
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
                await loadProfile()
                await loadPosts()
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
        await loadProfile()
        await loadPosts()

        NotificationCenter.default.post(name: .userDidRefreshFeed, object: nil)
      }
    }
    .pageTitle(
      "@" + self.username,
      placement: .leading,
      font: isProfileTab
        ? SFont.title : SFont.sized(to: .headline, weight: .prominent),
    )
    .toolbar {
      if !isProfileSelf {
        profileActionsToolbar()
      }
    }
    .task(id: userId) {
      await loadProfile()
      await loadPosts()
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
    proxy: ScrollViewProxy
  )
    -> some View
  {
    LazyVStack(spacing: 0) {
      profileHeader(user: user)

      if isLoadingPosts {
        ProgressView()
          .padding(.top)
      } else if let error {
        ErrorScreen(
          errorString: error,
          source: "UserView",
          onRetry: { await loadPosts(reset: true) }
        )
      } else {
        if let feed = postModel.first, !feed.posts.isEmpty {
          postsContent(posts: feed.posts, scrollProxy: proxy)
        } else {
          emptyMessage
        }
      }
    }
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
      PostView(post: post, showAuthor: false)
        .id(post.id)
        .geometryGroup()
        .transition(.opacity.combined(with: .scale(scale: 0.95)))
        .onAppear {
          handlePostAppear(at: index, totalCount: posts.count)
        }
    }

    if canLoadMore {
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
      ProfileDisplayNameView(user: user, largeTitle: true, showUsername: false)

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

  func handlePostAppear(at index: Int, totalCount: Int) {
    guard index >= totalCount - 3,
      canLoadMore
    else { return }

    Task {
      await loadPosts()
    }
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

  func loadPosts(reset: Bool = false) async {
    let result = await PostService.getPostsForFeedCursor(
      feedType: .profile,
      userId: userId,
      beforeTimestamp: cursor,
      limit: 10
    )

    switch result {
    case .success(let fetchedPosts):
      for post in fetchedPosts {
        context.insert(Post.init(from: post))
      }

      cursor = fetchedPosts.last?.post.createdAt
      canLoadMore = fetchedPosts.count >= 10  // TODO: this is terrible
    case .failure(let error):
      self.error = error.localizedDescription
    }
  }
}

#Preview {
  NavigationStack {
    UserView(
      userId: 1,
      username: "wesley",
      isProfileTab: true,
    )
    .environment(AuthManager())
  }
}
