//import PostHog
//import SwiftUI
//
//enum FeedState {
//  case idle
//  case loading
//  case caughtUp
//  case loaded([Post])
//  case failed(Error)
//}
//
//extension Foundation.Notification.Name {
//  static let userDidRefreshFeed = Foundation.Notification.Name(
//    "userDidRefreshFeed"
//  )
//
//  static let userRefreshingFeed = Foundation.Notification.Name(
//    "userRefreshingFeed"
//  )
//}
//
//@MainActor @Observable class FeedViewModel {
//  var feedType: FeedType
//  var userId: Int?
//  var canLoadMore: Bool = true
//  var state: FeedState = .idle
//  var refreshTrigger: Bool = false
//  private var isLoadingMore: Bool = false
//
//  private var cursor: Date?
//  private let fetchLimit = 10
//
//  private var sessionStartTimestamp: Date = Date()
//  private var sessionEndTimestamp: Date = Date()
//  private(set) var isShowingCaughtUpFooter: Bool = false
//  private(set) var isCaughtUpFooterDismissed: Bool = false
//
//  private var postIdsSeen: Set<Int> = Set()
//
//  init(feedType: FeedType, userId: Int? = nil) {
//    self.feedType = feedType
//    self.userId = userId
//  }
//
//  var isLoading: Bool {
//    if case .loading = state {
//      return true
//    }
//
//    return false
//  }
//
//  func loadPosts(preserveCurrentState: Bool = false, reset: Bool = false) async {
//    guard !isLoadingMore else { return }
//    isLoadingMore = true
//    defer {
//      isLoadingMore = false
//    }
//
//    if reset {
//      cursor = nil
//      sessionEndTimestamp = Date()
//      refreshTrigger.toggle()
//      postIdsSeen.removeAll()
//    }
//    if !preserveCurrentState {
//      state = .loading
//    }
//
//    let result = await postManager.loadFeed(
//      feedType: feedType,
//      userId: userId,
//      beforeTimestamp: cursor,
//      limit: fetchLimit
//    )
//
//    switch result {
//    case .success(var newPosts):
//      // are we all caught up?
//      let isCaughtUpFeatureEnabled: Bool = UserDefaults.standard.bool(
//        forKey: "caught_up_enabled"
//      )
//
//      let caughtUpCursor = SessionHistoryService.getCatchUpThreshold(feedType: feedType)
//      if let caughtUpCursor,
//        let mostRecentPostTimestamp = newPosts.first?.post.createdAt,
//        caughtUpCursor > mostRecentPostTimestamp,
//        !isCaughtUpFooterDismissed,
//        isCaughtUpFeatureEnabled
//      {
//        state = .caughtUp
//        return
//      }
//
//      // will we catch up?
//      if let caughtUpCursor,
//        newPosts.contains(where: { $0.post.createdAt < caughtUpCursor }),
//        !isCaughtUpFooterDismissed, isCaughtUpFeatureEnabled
//      {
//        newPosts = newPosts.filter({ $0.post.createdAt > caughtUpCursor })
//        isShowingCaughtUpFooter = true
//      }
//
//      cursor = newPosts.last?.post.createdAt ?? cursor
//      canLoadMore = newPosts.count >= fetchLimit  // this is dumb, need a flag from API
//
//      // append to feed
//      if case .loaded(let currentPosts) = state, !reset {
//        state = .loaded(currentPosts + newPosts)
//      } else {
//        state = .loaded(newPosts)
//      }
//    case .failure(let error):
//      state = .failed(error)
//    }
//  }
//
//  func toggleLike(on post: Post) async {
//    await postManager.togglePostLiked(id: post.id)
//  }
//
//  func incrementCommentCount(on post: Post) async {
//    postManager.incrementCommentCount(for: post.id)
//  }
//
//  func deletePost(on post: Post) {
//    guard case .loaded(let posts) = state else { return }
//    withAnimation {
//      state = .loaded(posts.filter { $0.id != post.id })
//    }
//    PostHogSDK.shared.capture("post_deleted")
//    Task {
//      await postManager.deletePost(id: post.id)
//    }
//  }
//
//  func setHasReachedCaughtUp() {
//    PostHogSDK.shared.capture(
//      "feed_caught_up",
//      properties: ["post_count": postIdsSeen.count]
//    )
//
//    if let caughtUp = SessionHistoryService.getCatchUpThreshold(feedType: feedType) {
//      sessionStartTimestamp = min(sessionEndTimestamp, caughtUp)
//      persistSession()
//    }
//  }
//
//  func setContinuePastCaughtUp() async {
//    if case .caughtUp = state {
//      state = .loading
//    }
//
//    canLoadMore = true
//
//    isCaughtUpFooterDismissed = true
//    await loadPosts(preserveCurrentState: true)
//  }
//
//  func handlePostAppear(for post: Post, at index: Int) {
//    markPostAsSeen(for: post)
//    loadMorePostsIfNeeded(at: index)
//    postIdsSeen.insert(post.id)
//  }
//
//  private func markPostAsSeen(for post: Post) {
//    sessionStartTimestamp = min(sessionStartTimestamp, post.post.createdAt)
//  }
//
//  private func loadMorePostsIfNeeded(at index: Int) {
//    guard case .loaded(let currentPostIds) = state,
//      index >= currentPostIds.count - 3,
//      canLoadMore,
//      !isLoadingMore
//    else { return }
//
//    Task {
//      await loadPosts(preserveCurrentState: true)
//    }
//  }
//
//  func persistSession() {
//    SessionHistoryService.saveSessionHistory(
//      feedType: feedType,
//      sessionStart: sessionStartTimestamp,
//      sessionEnd: sessionEndTimestamp
//    )
//
//    PostHogSDK.shared.capture(
//      "feed_session_over",
//      properties: ["post_count": postIdsSeen.count]
//    )
//  }
//}
