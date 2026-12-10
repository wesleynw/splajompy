import PostHog
import SwiftData
import SwiftUI

struct StandalonePostView: View {
  let postId: Int

  @State private var commentsViewModel: CommentsContainerView.ViewModel

  @State private var isLoading: Bool = false
  @State private var error: String?

  @Namespace private var replyNamespace: Namespace.ID

  @Environment(\.dismiss) private var dismiss

  @Environment(\.modelContext) var context: ModelContext

  @Query var postQuery: [Post]

  init(postId: Int) {
    self.postId = postId
    self.commentsViewModel = CommentsContainerView.ViewModel(postId: postId)
    _postQuery = Query(filter: Post.predicate(postId: postId))
  }

  var body: some View {
    let handlePostDeleted: () -> Void = {  // TODO: wtf is this?
      Task {
        // TODO: impl
        dismiss()
      }
    }

    ScrollViewReader { proxy in
      ScrollView {
        if !postQuery.isEmpty, let post = postQuery.first {
          VStack {
            PostView(
              post: post,
              showAuthor: true,
              isStandalone: true,
            )
            .allowsHitTesting(
              commentsViewModel.respondingToComment?.commentId == nil
            )
            .animation(
              .default,
              value: commentsViewModel.respondingToComment?.commentId
            )

            CommentsContainerView(
              postId: postId,
              viewModel: commentsViewModel,
              replyNamespace: replyNamespace,
              enableReplySwipeGesture: true,
            )
          }
          .blur(radius: commentsViewModel.respondingToComment != nil ? 6 : 0)
          #if os(macOS)
            .frame(maxWidth: 600)
            .frame(maxWidth: .infinity)
            .padding(.bottom, 200)
          #endif
        }
      }
      .frame(maxWidth: .infinity)
      .onChange(of: commentsViewModel.pendingScrollCommentId) { _, id in
        guard let id else { return }
        withAnimation {
          proxy.scrollTo(
            id,
            anchor: commentsViewModel.commentSortOrder == "Oldest First"
              ? .bottom : .top
          )
        }
        commentsViewModel.pendingScrollCommentId = nil
      }
      .overlay {
        if let error {
          ErrorScreen(
            errorString: error,
            source: "StandalonePostView",
            onRetry: {
              async let post: () = loadPost()
              async let comments: () = commentsViewModel.loadComments()

              let _ = await (post, comments)
            }
          )
        } else if isLoading {
          ProgressView()
            #if os(macOS)
              .controlSize(.small)
            #endif

        }
      }
      .scrollDismissesKeyboard(.interactively)
      .scrollDisabled(commentsViewModel.respondingToComment?.commentId != nil)
      .refreshable {
        async let post: () = await loadPost()
        async let comments: () = await commentsViewModel.loadComments(
          useLoadingState: false
        )

        let _ = await (post, comments)
        NotificationCenter.default.post(name: .userDidRefreshFeed, object: nil)
      }
      .task {
        // TODO: simultaneous fetch
        await loadPost()
        await commentsViewModel.loadComments(useLoadingState: false)
      }
      .pageTitle("Post")
      .toolbar {
        #if os(macOS)
          ToolbarItem {
            Spacer()
          }
        #endif

        ToolbarItem {
          if let post = postQuery.first {
            PostActionMenu(
              post: post,
              showAuthor: true,
              onPostDeleted: handlePostDeleted,
              onPostPinned: {},
              onPostUnpinned: {}
            ) {
              Label("More", systemImage: "ellipsis.circle")
            }
          }
        }
      }
      .safeAreaInset(edge: .bottom) {
        CommentInputView(
          viewModel: commentsViewModel,
          replyNamespace: replyNamespace,
        )
      }
    }
  }

  private func loadPost() async {
    let response = await PostService.getPostById(postId: self.postId)

    switch response {
    case .success(let success):
      context.insert(Post.init(from: success))
    case .failure(let error):
      self.error = error.localizedDescription
    }
  }
}

#Preview {
  NavigationStack {
    StandalonePostView(postId: 4315)
      .environment(AuthManager())
  }
}
