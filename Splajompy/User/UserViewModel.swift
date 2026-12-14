import SwiftUI

extension UserView {
  @MainActor @Observable class ViewModel {
    private let userId: Int
    private var profileService: UserStoreProtocol
    private var lastPostTimestamp: Date?
    private let fetchLimit = 10
    private let postCache: PostCache

    var feedState: FeedState = .idle
    var updateError: String?
    var isLoading: Bool = false
    var isLoadingFollowButton: Bool = false
    var isLoadingBlockButton: Bool = false
    var canLoadMorePosts: Bool = true
    var isLoadingMorePosts: Bool = false

    init(
      userId: Int,
      postCache: PostCache = .shared,
      profileService: UserStoreProtocol = UserStore()
    ) {
      self.userId = userId
      self.postCache = postCache
      self.profileService = profileService
    }

    func loadProfileAndPosts(reset: Bool = false) async {
      async let postsResult = postCache.loadFeed(
        feedType: .profile,
        userId: userId,
        beforeTimestamp: nil,
        limit: fetchLimit
      )

      let posts = await postsResult

      switch posts {
      case .success(let fetchedPosts):
        lastPostTimestamp = fetchedPosts.last?.createdAt
        canLoadMorePosts = fetchedPosts.count >= fetchLimit
        feedState = .loaded(fetchedPosts)
      case .failure(let error):
        feedState = .failed(error)
      }
    }

    func loadPosts(reset: Bool = false) async {
      defer {
        isLoadingMorePosts = false
      }

      let result = await postCache.loadFeed(
        feedType: .profile,
        userId: userId,
        beforeTimestamp: lastPostTimestamp,
        limit: fetchLimit
      )

      switch result {
      case .success(let fetchedPosts):
        let existing: [Post] = {
          if case .loaded(let existingPosts) = feedState {
            return existingPosts
          }
          return []
        }()

        let merged = reset ? fetchedPosts : existing + fetchedPosts
        lastPostTimestamp = fetchedPosts.last?.createdAt
        canLoadMorePosts = fetchedPosts.count >= fetchLimit
        feedState = .loaded(merged)
      case .failure(let error):
        feedState = .failed(error)
      }
    }

    /// Posts to display, excluding any deleted anywhere in the app.
    var visiblePosts: [Post] {
      guard case .loaded(let posts) = feedState else { return [] }
      return posts.filter { !$0.isDeleted }
    }

    func pinPost(_ post: Post) {
      Task {
        let success = await postCache.pin(post)
        if success {
          reorderPostsForPin(pinningPost: post)
        }
      }
    }

    func unpinPost(_ post: Post) {
      Task {
        let success = await postCache.unpin(post)
        if success {
          repositionPostChronologically(post)
        }
      }
    }

    func handlePostAppear(at index: Int, totalCount: Int) {
      guard case .loaded(_) = feedState,
        index >= totalCount - 3,
        canLoadMorePosts,
        !isLoadingMorePosts
      else { return }

      isLoadingMorePosts = true

      Task {
        await loadPosts()
      }
    }

    func reorderPostsForPin(pinningPost: Post) {
      guard case .loaded(var currentPosts) = feedState else { return }

      // if the top post is being unpinned, move it to its chronological placement
      if let previousPinnedPost = currentPosts.first,
        previousPinnedPost.isPinned
      {
        repositionPostChronologically(previousPinnedPost)
      }

      // move newly pinned post to top
      currentPosts.removeAll { $0.id == pinningPost.id }
      currentPosts.insert(pinningPost, at: 0)

      feedState = .loaded(currentPosts)
    }

    private func repositionPostChronologically(
      _ post: Post,
    ) {
      guard case .loaded(var currentPosts) = feedState else { return }

      if let insertIndex = currentPosts.firstIndex(where: {
        $0.createdAt < post.createdAt
      }) {
        currentPosts.removeAll(where: { $0.id == post.id })
        currentPosts.insert(post, at: insertIndex)
      }

      feedState = .loaded(currentPosts)
    }
  }
}
