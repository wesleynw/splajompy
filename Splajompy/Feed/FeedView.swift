import PostHog
import SwiftData
import SwiftUI

struct FeedView: View {
  @State private var isShowingNewPostView: Bool = false
  @State private var error: String? = nil
  @State private var isLoading: Bool = false
  @State private var isCaughtUp: Bool = false

  @State private var cursor: Date?
  private let fetchLimit = 10

  @State private var sessionStartTimestamp: Date = Date()
  @State private var sessionEndTimestamp: Date = Date()
  @State private(set) var isShowingCaughtUpFooter: Bool = false
  @State private(set) var isCaughtUpFooterDismissed: Bool = false
  @State private var canLoadMore: Bool = true

  @Namespace var namespace

  @Environment(\.scenePhase) private var scenePhase
  @Environment(\.modelContext) var context: ModelContext

  @AppStorage("selectedFeedType") private var selectedFeedType: FeedType = .all

  @Query var listModel: [OrderedPostList]

  init() {
    let savedRawValue =
      UserDefaults.standard.string(forKey: "selectedFeedType")
      ?? FeedType.all.rawValue
    let initialFeedType = FeedType(rawValue: savedRawValue) ?? .all

    let predicate = OrderedPostList.predicate(
      listType: initialFeedType.toOrderedPostListType
    )
    _listModel = Query(filter: predicate)
  }

  var body: some View {
    mainContent
      .task {
        await loadPosts()
      }
      .onChange(of: selectedFeedType) { _, newFeedType in
        Task {
          await loadPosts()
        }
      }
      .onReceive(NotificationCenter.default.publisher(for: .userRefreshingFeed)) { _ in
        Task {
          await loadPosts()
        }
      }
      #if os(iOS)
        .fullScreenCover(isPresented: $isShowingNewPostView) {
          NewPostView(
            onPostCreated: {
              await loadPosts(reset: true)
            }
          )
          .modify {
            if #available(iOS 18, *) {
              $0.navigationTransition(.zoom(sourceID: "zoom", in: namespace))
            }
          }
          .postHogScreenView()
          .interactiveDismissDisabled()
        }
      #else
        .sheet(isPresented: $isShowingNewPostView) {
          NewPostView(
            onPostCreated: {
              await loadPosts()
            }
          )
          .postHogScreenView()
          .interactiveDismissDisabled()
        }
      #endif
      .sensoryFeedback(.selection, trigger: isShowingNewPostView)
      .toolbar {
        if #available(iOS 26, macOS 26, *) {
          ToolbarItem(
            placement: {
              #if os(iOS)
                .topBarLeading
              #else
                .navigation
              #endif
            }()
          ) {
            FeedTypeToggle(selectedFeedType: $selectedFeedType)
          }
          .sharedBackgroundVisibility(.hidden)
        } else {
          ToolbarItem(
            placement: {
              #if os(iOS)
                .topBarLeading
              #else
                .principal
              #endif
            }()
          ) {
            FeedTypeToggle(selectedFeedType: $selectedFeedType)
          }
        }

        #if os(macOS)
          ToolbarItem {
            Spacer()
          }

          ToolbarItemGroup(placement: .automatic) {
            Button {
              Task {
                await loadPosts(reset: true)
              }
            } label: {
              Image(systemName: "arrow.clockwise")
            }
          }

          if #available(macOS 26, *) {
            ToolbarSpacer(.fixed)
          }
        #endif

        ToolbarItem(
          placement: {
            #if os(iOS)
              .topBarTrailing
            #else
              .primaryAction
            #endif
          }()
        ) {
          Button {
            isShowingNewPostView = true
          } label: {
            Image(systemName: "plus")
          }
          .foregroundStyle(.primary)
          .keyboardShortcut("n")
          .modify {
            if #available(iOS 18, *) {
              $0.matchedTransitionSource(id: "zoom", in: namespace)
            }
          }
        }
      }
  }

  @ViewBuilder
  private var mainContent: some View {
    ScrollView(.vertical) {
      Text(listModel.description)
      LazyVStack(spacing: 0) {
        if let model = listModel.first, !model.posts.isEmpty {
          postList(posts: model.posts)

          FeedFooterView(
            showCaughtUpBanner: isShowingCaughtUpFooter
              && !isCaughtUpFooterDismissed,
            canLoadMore: canLoadMore,
            setHasReachedCaughtUp: setHasReachedCaughtUp,
            continuePastCaughtUp: {
              Task { await setContinuePastCaughtUp() }
            }
          )
        }
      }
    }
    .modify {
      if #available(iOS 26, macOS 26, *) {
        $0.scrollEdgeEffectStyle(.hard, for: .top)
      }
    }
    .refreshable {
      // I don't particularly understand why, but this needs to be wrapped in an unstructured task to avoid task cancellation
      // in some contexts. Previously, if you opened the app switcher while this was loading, it would cancel the task immediately
      // and show an error screen.
      await Task {
        await loadPosts(reset: true)
        NotificationCenter.default.post(name: .userDidRefreshFeed, object: nil)
        PostHogSDK.shared.capture("feed_refreshed")
      }.value
    }
    .onChange(of: scenePhase) { _, newValue in
      if newValue != .active {
        persistSession()
      }
    }
    .overlay {
      if let error {
        ErrorScreen(
          errorString: error,
          source: "FeedView",
          onRetry: {
            await loadPosts(reset: true)
          }
        )
        .frame(maxWidth: .infinity, maxHeight: .infinity)
      } else if isLoading {
        ProgressView()
          #if os(macOS)
            .controlSize(.small)
          #endif
          .frame(maxWidth: .infinity, maxHeight: .infinity)
      } else if isCaughtUp {
        CaughtUpView(onContinue: {
          Task {
            await setContinuePastCaughtUp()
          }
        })
        .onChange(of: scenePhase) { _, newValue in
          if newValue == .active {
            Task {
              await loadPosts(reset: true)
            }
          }
        }
      }
    }
  }

  @ContentBuilder
  private func postList(posts: [Post]) -> some View {
    ForEach(Array(posts.enumerated()), id: \.element.id) {
      index,
      post in

      PostView(
        post: post,
        showAuthor: true,
      )
      .onAppear {
        handlePostAppear(for: post, at: index)
      }
      .geometryGroup()
      .transition(.opacity.combined(with: .scale(scale: 0.95)))
      #if os(macOS)
        .frame(maxWidth: 600)
      #endif
    }
  }

  private var emptyMessage: some View {
    VStack {
      Text("No posts yet.")
        .font(SFont.sized(to: .title2, weight: .body))
        .padding(.top, 40)
    }
    .frame(maxWidth: .infinity, alignment: .center)
  }

  private func loadPosts(reset: Bool = false) async {
    guard !isLoading else { return }
    isLoading = true
    defer {
      isLoading = false
    }

    if reset {
      cursor = nil
      sessionEndTimestamp = Date()
    }

    let result = await PostService.getPostsForFeedCursor(
      feedType: selectedFeedType,
      beforeTimestamp: cursor,
      limit: fetchLimit
    )

    switch result {
    case .success(var newPosts):
      // are we all caught up?
      let isCaughtUpFeatureEnabled: Bool = UserDefaults.standard.bool(
        forKey: "caught_up_enabled"
      )

      let caughtUpCursor = SessionHistoryService.getCatchUpThreshold(
        feedType: selectedFeedType
      )
      if let caughtUpCursor,
        let mostRecentPostTimestamp = newPosts.first?.post.createdAt,
        caughtUpCursor > mostRecentPostTimestamp,
        !isCaughtUpFooterDismissed,
        isCaughtUpFeatureEnabled
      {
        isCaughtUp = true
        return
      }

      // will we catch up?
      if let caughtUpCursor,
        newPosts.contains(where: { $0.post.createdAt < caughtUpCursor }),
        !isCaughtUpFooterDismissed, isCaughtUpFeatureEnabled
      {
        newPosts = newPosts.filter({ $0.post.createdAt > caughtUpCursor })
        isShowingCaughtUpFooter = true
      }

      cursor = newPosts.last?.post.createdAt ?? cursor
      canLoadMore = newPosts.count >= fetchLimit  // this is dumb, need a flag from API

      for post in newPosts {
        context.insert(Post(from: post))
      }
    case .failure(let error):
      self.error = error.localizedDescription
    }
  }

  func handlePostAppear(for post: Post, at index: Int) {
    markPostAsSeen(for: post)
    loadMorePostsIfNeeded(at: index)
  }

  private func markPostAsSeen(for post: Post) {
    sessionStartTimestamp = min(sessionStartTimestamp, post.createdAt)
  }

  private func loadMorePostsIfNeeded(at index: Int) {
    guard let model = listModel.first,
      index >= model.posts.count - 3,
      canLoadMore,
      !isLoading
    else { return }

    Task {
      await loadPosts()
    }
  }

  func setHasReachedCaughtUp() {
    PostHogSDK.shared.capture("feed_caught_up")

    if let caughtUp = SessionHistoryService.getCatchUpThreshold(
      feedType: selectedFeedType
    ) {
      sessionStartTimestamp = min(sessionEndTimestamp, caughtUp)
      persistSession()
    }
  }

  func setContinuePastCaughtUp() async {
    canLoadMore = true

    isCaughtUpFooterDismissed = true
    await loadPosts()
  }

  func persistSession() {
    SessionHistoryService.saveSessionHistory(
      feedType: selectedFeedType,
      sessionStart: sessionStartTimestamp,
      sessionEnd: sessionEndTimestamp
    )

    PostHogSDK.shared.capture("feed_session_over")
  }
}

extension Foundation.Notification.Name {
  static let userDidRefreshFeed = Foundation.Notification.Name(
    "userDidRefreshFeed"
  )

  static let userRefreshingFeed = Foundation.Notification.Name(
    "userRefreshingFeed"
  )
}
