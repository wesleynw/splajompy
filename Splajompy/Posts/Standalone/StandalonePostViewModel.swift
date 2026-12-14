import Foundation
import SwiftUI

enum PostState {
  case idle
  case loading
  case loaded(Post)
  case failed(Error)
}

extension StandalonePostView {
  @MainActor @Observable class ViewModel {
    var state: PostState = .idle

    private let postId: Int
    private let postCache: PostCache

    init(postId: Int, postCache: PostCache = .shared) {
      self.postId = postId
      self.postCache = postCache
    }

    /// Shows the cached post immediately (e.g. when navigating from a feed), then refreshes it.
    /// The refresh updates the same instance in place, so the feed sees fresh data too.
    func load() async {
      if let cached = postCache.post(id: postId) {
        state = .loaded(cached)
      } else {
        state = .loading
      }

      switch await postCache.loadPost(id: postId) {
      case .success(let post):
        state = .loaded(post)
      case .failure(let error):
        // keep showing the cached copy if we have one
        if case .loaded = state { return }
        state = .failed(error)
      }
    }
  }
}
