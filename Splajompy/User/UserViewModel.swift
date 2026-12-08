//import PostHog
//import SwiftUI
//
//extension UserView {
//  @MainActor @Observable class ViewModel {
//    private let userId: Int
//    private var profileService: UserStoreProtocol
//    private var lastPostTimestamp: Date?
//    private let fetchLimit = 10
//
//    var feedState: FeedState = .idle
//    var updateError: String?
//    var isLoading: Bool = false
//    var isLoadingFollowButton: Bool = false
//    var isLoadingBlockButton: Bool = false
//    var canLoadMorePosts: Bool = true
//    var isLoadingMorePosts: Bool = false
//
//    init(
//      userId: Int,
//      postManager: PostStore,
//      profileService: UserStoreProtocol = UserStore()
//    ) {
//      self.userId = userId
//      self.postManager = postManager
//      self.profileService = profileService
//    }
//
//    func loadProfileAndPosts(reset: Bool = false) async {
//      async let postsResult = postManager.loadFeed(
//        feedType: .profile,
//        userId: userId,
//        beforeTimestamp: nil,
//        limit: fetchLimit
//      )
//
//      let posts = await postsResult
//
//      switch posts {
//      case .success(let fetchedPosts):
//        lastPostTimestamp = fetchedPosts.last?.post.createdAt
//        canLoadMorePosts = fetchedPosts.count >= fetchLimit
//        feedState = .loaded(fetchedPosts)
//      case .failure(let error):
//        feedState = .failed(error)
//      }
//    }
//
//    func loadPosts(reset: Bool = false) async {
//      defer {
//        isLoadingMorePosts = false
//      }
//
//      let result = await postManager.loadFeed(
//        feedType: .profile,
//        userId: userId,
//        beforeTimestamp: lastPostTimestamp,
//        limit: fetchLimit
//      )
//
//      switch result {
//      case .success(let fetchedPosts):
//        let existing: [Post] = {
//          if case .loaded(let existingPosts) = feedState {
//            return existingPosts
//          }
//          return []
//        }()
//
//        let merged = reset ? fetchedPosts : existing + fetchedPosts
//        lastPostTimestamp = fetchedPosts.last?.post.createdAt
//        canLoadMorePosts = fetchedPosts.count >= fetchLimit
//        feedState = .loaded(merged)
//      case .failure(let error):
//        feedState = .failed(error)
//      }
//    }
//
//    func toggleLike(on post: Post) {
//      Task {
//        await postManager.togglePostLiked(id: post.id)
//      }
//    }
//
//    func deletePost(on post: Post) {
//      guard case .loaded(let currentPosts) = feedState else { return }
//
//      let updated = currentPosts.filter { $0.id != post.id }
//      withAnimation {
//        feedState = .loaded(updated)
//      }
//
//      PostHogSDK.shared.capture("post_deleted")
//      Task {  // TODO: optimistic update?
//        await postManager.deletePost(id: post.id)
//      }
//    }
//
//    func pinPost(_ post: Post) {
//      Task {
//        let success = await postManager.pinPost(id: post.id)
//        if success {
//          reorderPostsForPin(pinningPost: post)
//        }
//      }
//    }
//
//    func unpinPost(_ post: Post) {
//      Task {
//        let success = await postManager.unpinPost()
//        if success {
//          repositionPostChronologically(post)
//        }
//      }
//    }
//
//    func handlePostAppear(at index: Int, totalCount: Int) {
//      guard case .loaded(_) = feedState,
//        index >= totalCount - 3,
//        canLoadMorePosts,
//        !isLoadingMorePosts
//      else { return }
//
//      isLoadingMorePosts = true
//
//      Task {
//        await loadPosts()
//      }
//    }
//
//    func reorderPostsForPin(pinningPost: Post) {
//      guard case .loaded(var currentPosts) = feedState else { return }
//
//      // if the top post is being unpinned, move it to its chronological placement
//      if let previousPinnedPost = currentPosts.first,
//        previousPinnedPost.isPinned
//      {
//        repositionPostChronologically(previousPinnedPost)
//      }
//
//      // move newly pinned post to top
//      currentPosts.removeAll { $0.id == pinningPost.id }
//      currentPosts.insert(pinningPost, at: 0)
//
//      feedState = .loaded(currentPosts)
//    }
//
//    private func repositionPostChronologically(
//      _ post: Post,
//    ) {
//      guard case .loaded(var currentPosts) = feedState else { return }
//
//      if let insertIndex = currentPosts.firstIndex(where: {
//        $0.post.createdAt < post.post.createdAt
//      }) {
//        currentPosts.removeAll(where: { $0.id == post.id })
//        currentPosts.insert(post, at: insertIndex)
//      }
//
//      feedState = .loaded(currentPosts)
//    }
//  }
//}
