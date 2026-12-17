import Foundation
import Testing

@testable import Splajompy

@MainActor
struct PostCacheTests {
  @Test func upsert_ReturnsSameInstanceAndUpdatesInPlace() {
    let cache = PostCache(postService: MockPostService())

    let first = cache.upsert(Mocks.post1)

    var updated = Mocks.post1
    updated.commentCount = 5
    updated.isLiked = true
    let second = cache.upsert(updated)

    #expect(first === second)
    #expect(first.commentCount == 5)
    #expect(first.isLiked)
  }

  @Test func loadFeedAndLoadPost_ShareInstances() async throws {
    let cache = PostCache(postService: MockPostService())

    let feed = try await cache.loadFeed(
      feedType: .all,
      beforeTimestamp: nil,
      limit: 10
    ).get()
    let fromFeed = try #require(feed.first)

    let standalone = try await cache.loadPost(id: fromFeed.id).get()

    #expect(fromFeed === standalone)
  }

  @Test func toggleLike_UpdatesSharedInstance() async throws {
    let cache = PostCache(postService: MockPostService())
    let post = try await cache.loadPost(id: 0).get()
    let wasLiked = post.isLiked

    await cache.toggleLike(post)

    #expect(post.isLiked == !wasLiked)
    #expect(cache.post(id: 0)?.isLiked == !wasLiked)
  }

  @Test func delete_RemovesPostFromCache() async throws {
    let cache = PostCache(postService: MockPostService())
    let post = try await cache.loadPost(id: 0).get()

    let success = await cache.delete(post)

    #expect(success)
    #expect(cache.post(id: 0) == nil)
  }

  @Test func delete_RemovesPostFromFeed() async throws {
    let cache = PostCache(postService: MockPostService())
    let viewModel = FeedViewModel(feedType: .all, postCache: cache)
    await viewModel.loadPosts()
    let post = try #require(viewModel.posts.first)

    await cache.delete(post)

    #expect(!viewModel.posts.contains { $0.id == post.id })
  }

  @Test func delete_RestoresPostOnFailure() async {
    let cache = PostCache(postService: MockPostService())
    // Mocks.post1 doesn't exist in the mock service, so the delete request fails.
    let post = cache.upsert(Mocks.post1)

    let success = await cache.delete(post)

    #expect(!success)
    #expect(cache.post(id: post.id) === post)
  }
}
