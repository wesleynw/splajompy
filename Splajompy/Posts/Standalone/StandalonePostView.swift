import PostHog
import SwiftUI

struct StandalonePostView: View {
  let postId: Int

  @State private var viewModel: ViewModel
  @State private var commentsViewModel: CommentsContainerView.ViewModel
  @Namespace private var replyNamespace: Namespace.ID

  @Environment(\.dismiss) private var dismiss

  init(postId: Int, postCache: PostCache = .shared) {
    self.postId = postId
    _viewModel = State(
      wrappedValue: ViewModel(postId: postId, postCache: postCache)
    )
    _commentsViewModel = State(
      wrappedValue: CommentsContainerView.ViewModel(
        postId: postId,
        postCache: postCache
      )
    )
  }

  var body: some View {
    ScrollViewReader { proxy in
      ScrollView {
        if case .loaded(let post) = viewModel.state {
          VStack {
            PostView(post: post, showAuthor: true, isStandalone: true)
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
        switch viewModel.state {
        case .idle, .loading:
          ProgressView()
            #if os(macOS)
              .controlSize(.small)
            #endif
        case .loaded:
          EmptyView()
        case .failed(let error):
          ErrorScreen(
            errorString: error.localizedDescription,
            source: "StandalonePostView",
            onRetry: {
              async let post: () = viewModel.load()
              async let comments: () = commentsViewModel.loadComments()

              let _ = await (post, comments)
            }
          )
        }
      }
      .scrollDismissesKeyboard(.interactively)
      .scrollDisabled(commentsViewModel.respondingToComment?.commentId != nil)
      .refreshable {
        async let post: () = await viewModel.load()
        async let comments: () = await commentsViewModel.loadComments(
          useLoadingState: false
        )

        let _ = await (post, comments)
        NotificationCenter.default.post(name: .userDidRefreshFeed, object: nil)
      }
      .task {
        await viewModel.load()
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
          let post: Post? =
            if case .loaded(let p) = viewModel.state { p } else { nil }
          PostActionMenu(
            post: post,
            showAuthor: true,
            onPostDeleted: { dismiss() }
          ) {
            Label("More", systemImage: "ellipsis.circle")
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
}

#Preview {
  NavigationStack {
    let postCache = PostCache(postService: MockPostService())
    StandalonePostView(postId: 4315, postCache: postCache)
      .environment(AuthManager())
      .environment(postCache)
  }
}
