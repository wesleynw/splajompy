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
        feedState = .loaded(postIds: fetchedPosts.map(\.id))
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
        let existing: [Int] = {
          if case .loaded(let existingIds) = feedState {
            return existingIds
          }
          return []
        }()

        let fetchedIds = fetchedPosts.map(\.id)
        let merged = reset ? fetchedIds : existing + fetchedIds
        lastPostTimestamp = fetchedPosts.last?.createdAt
        canLoadMorePosts = fetchedPosts.count >= fetchLimit
        feedState = .loaded(postIds: merged)
      case .failure(let error):
        feedState = .failed(error)
      }
    }

    var posts: [Post] {
      guard case .loaded(let ids) = feedState else { return [] }
      return postCache.posts(ids: ids)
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
      guard index >= totalCount - 3 else { return }
      loadMorePosts()
    }

    func loadMorePosts() {
      guard case .loaded = feedState, canLoadMorePosts, !isLoadingMorePosts
      else { return }

      isLoadingMorePosts = true

      Task {
        await loadPosts()
      }
    }

    func reorderPostsForPin(pinningPost: Post) {
      // if the top post is being unpinned, move it to its chronological placement
      if let previousPinnedPost = posts.first,
        previousPinnedPost.isPinned
      {
        repositionPostChronologically(previousPinnedPost)
      }

      guard case .loaded(var ids) = feedState else { return }

      // move newly pinned post to top
      ids.removeAll { $0 == pinningPost.id }
      ids.insert(pinningPost.id, at: 0)

      feedState = .loaded(postIds: ids)
    }

    private func repositionPostChronologically(
      _ post: Post,
    ) {
      guard case .loaded(var ids) = feedState else { return }

      let others = posts.filter { $0.id != post.id }
      if let insertBefore = others.first(where: { $0.createdAt < post.createdAt }),
        let insertIndex = ids.filter({ $0 != post.id }).firstIndex(of: insertBefore.id)
      {
        ids.removeAll { $0 == post.id }
        ids.insert(post.id, at: insertIndex)
      }

      feedState = .loaded(postIds: ids)
    }
  }
}
