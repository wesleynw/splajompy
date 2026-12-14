import Foundation
import Testing

@testable import Splajompy

struct CommentViewModelTests {
  @Test @MainActor func togglePostLike_ChildComment() async throws {
    let service = MockCommentService()

    let viewModel = CommentsContainerView.ViewModel(
      postId: 0,
      service: service,
      postCache: PostCache(postService: MockPostService())
    )

    await viewModel.loadComments()

    viewModel.text = NSAttributedString(string: "comment0")
    #expect(await viewModel.submitComment() == true)

    guard case .loaded(let afterParent) = viewModel.state else {
      Issue.record("Expected .loaded, got \( viewModel.state)")
      return
    }
    let parent = try #require(afterParent.first)
    #expect(parent.text == "comment0")

    viewModel.stageCommentReply(to: parent)
    viewModel.text = NSAttributedString(string: "comment1")
    #expect(await viewModel.submitComment() == true)

    guard case .loaded(let afterChild) = viewModel.state else {
      Issue.record("Expected .loaded, got \( viewModel.state)")
      return
    }
    let loadedParent = try #require(afterChild.first)
    let child = try #require(loadedParent.children?.first)

    await viewModel.toggleLike(for: loadedParent)
    await viewModel.toggleLike(for: child)

    guard case .loaded(let comments) = viewModel.state else {
      Issue.record("Expected .loaded, got \( viewModel.state)")
      return
    }

    #expect(comments.count == 1)
    var updatedParent = try #require(comments.first)
    #expect(updatedParent.isLiked == true)
    #expect(updatedParent.children?.count == 1)
    #expect(updatedParent.children?.first?.isLiked == true)

    await viewModel.toggleLike(for: loadedParent)
    await viewModel.toggleLike(for: child)

    guard case .loaded(let comments) = viewModel.state else {
      Issue.record("Expected .loaded, got \( viewModel.state)")
      return
    }

    #expect(comments.count == 1)
    updatedParent = try #require(comments.first)
    #expect(updatedParent.isLiked == false)
    #expect(updatedParent.children?.count == 1)
    #expect(updatedParent.children?.first?.isLiked == false)
  }

  @Test @MainActor func loadComments_UpdatesCachedPostCommentCount() async throws {
    let service = MockCommentService()
    let postService = MockPostService()
    let postCache = PostCache(postService: postService)

    // Every screen holds this same instance, so asserting on it covers all of them.
    let post = try await postCache.loadPost(id: 0).get()
    #expect(post.commentCount == 0)

    let viewModel = CommentsContainerView.ViewModel(
      postId: 0,
      service: service,
      postCache: postCache
    )

    viewModel.text = NSAttributedString(string: "comment0")
    _ = await viewModel.submitComment()

    await viewModel.loadComments()
    guard case .loaded(let currentComments) = viewModel.state else {
      Issue.record("Expected .loaded, got \( viewModel.state)")
      return
    }

    let comment0 = currentComments[0]

    viewModel.stageCommentReply(to: comment0)
    viewModel.text = NSAttributedString(string: "comment1")
    _ = await viewModel.submitComment()

    await viewModel.loadComments()

    #expect(postCache.post(id: 0) === post)
    #expect(post.commentCount == 2)

    guard case .loaded(let currentComments) = viewModel.state else {
      Issue.record("Expected .loaded, got \( viewModel.state)")
      return
    }

    let childComment = currentComments[0].children![0]
    await viewModel.deleteComment(childComment)

    guard case .loaded(let currentComments) = viewModel.state else {
      Issue.record("Expected .loaded, got \( viewModel.state)")
      return
    }

    #expect(currentComments.count == 1)
    #expect(post.commentCount == 1)
  }
}
