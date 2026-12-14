import PostHog
import SwiftUI

/// An identity map for posts: guarantees one `Post` instance per post ID for the lifetime
/// of the session, so every screen observes the same object.
///
/// Feeds and other screens own their own ordering (an array of `Post` references); this
/// type only dedupes and performs post actions with optimistic updates.
@MainActor @Observable
final class PostCache {
  static let shared = PostCache()

  // Views observe individual `Post` instances, not the cache itself, so inserting into the
  // cache shouldn't invalidate anything.
  @ObservationIgnored private var posts: [Int: Post] = [:]
  @ObservationIgnored private let postService: PostServiceProtocol

  init(postService: PostServiceProtocol = PostService()) {
    self.postService = postService
  }

  // MARK: - Identity map

  func post(id: Int) -> Post? {
    posts[id]
  }

  /// Returns the canonical instance for this post, updating it in place if it already exists.
  @discardableResult
  func upsert(_ dto: PostDTO) -> Post {
    if let existing = posts[dto.id] {
      existing.update(from: dto)
      return existing
    }
    let post = Post(from: dto)
    posts[post.id] = post
    return post
  }

  func upsert(_ dtos: [PostDTO]) -> [Post] {
    dtos.map { upsert($0) }
  }

  func removeAll() {
    posts.removeAll()
  }

  // MARK: - Loading

  func loadPost(id: Int) async -> Result<Post, Error> {
    await postService.getPostById(postId: id).map { upsert($0) }
  }

  func loadFeed(
    feedType: FeedType,
    userId: Int? = nil,
    beforeTimestamp: Date?,
    limit: Int
  ) async -> Result<[Post], Error> {
    await postService.getPostsForFeedCursor(
      feedType: feedType,
      userId: userId,
      beforeTimestamp: beforeTimestamp,
      limit: limit
    )
    .map { upsert($0) }
  }

  // MARK: - Actions

  func toggleLike(_ post: Post) async {
    let wasLiked = post.isLiked
    post.isLiked.toggle()

    let result = await postService.toggleLike(postId: post.id, isLiked: wasLiked)
    if case .failure = result {
      post.isLiked = wasLiked
    }
  }

  func vote(on post: Post, optionIndex: Int) async {
    guard let poll = post.poll, poll.currentUserVote == nil,
      poll.options.indices.contains(optionIndex)
    else { return }

    post.poll?.voteTotal += 1
    post.poll?.options[optionIndex].voteTotal += 1
    post.poll?.currentUserVote = optionIndex

    let result = await postService.voteOnPostPoll(
      postId: post.id,
      optionIndex: optionIndex
    )
    if case .failure = result {
      post.poll = poll
    }
  }

  /// Optimistically marks the post deleted (removing it from every list), reverting on failure.
  @discardableResult
  func delete(_ post: Post) async -> Bool {
    withAnimation { post.isDeleted = true }
    PostHogSDK.shared.capture("post_deleted")

    let result = await postService.deletePost(postId: post.id)
    if case .failure = result {
      withAnimation { post.isDeleted = false }
      return false
    }
    return true
  }

  func pin(_ post: Post) async -> Bool {
    let previouslyPinned = currentUserPinnedPost()
    previouslyPinned?.isPinned = false
    post.isPinned = true

    let result = await postService.pinPost(postId: post.id)
    if case .failure = result {
      post.isPinned = false
      previouslyPinned?.isPinned = true
      return false
    }
    return true
  }

  func unpin(_ post: Post) async -> Bool {
    post.isPinned = false

    let result = await postService.unpinPost()
    if case .failure = result {
      post.isPinned = true
      return false
    }
    return true
  }

  private func currentUserPinnedPost() -> Post? {
    guard let currentUserId = AuthManager.shared.currentUser?.userId else {
      return nil
    }
    return posts.values.first {
      $0.userId == currentUserId && $0.isPinned && !$0.isDeleted
    }
  }
}
