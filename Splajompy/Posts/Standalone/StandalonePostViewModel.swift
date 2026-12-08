//import Foundation
//import SwiftUI
//
//enum PostState {
//  case idle
//  case loading
//  case loaded(Post)
//  case failed(Error)
//}
//
//extension StandalonePostView {
//  @MainActor @Observable class ViewModel {
//    var state: PostState = .idle
//
//    private var postId: Int
//
//    init(postId: Int) {
//      self.postId = postId
//    }
//
//    func load(resetLoadingState: Bool = true) async {
//      if resetLoadingState {
//        state = .loading
//      }
//
//      state = await postManager.loadSingleCachedPost(postId: postId)
//    }
//
//    func toggleLike() {
//      Task {
//        await postManager.togglePostLiked(id: postId)
//      }
//    }
//  }
//}
