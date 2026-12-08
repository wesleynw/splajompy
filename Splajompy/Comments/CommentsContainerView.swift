import SwiftUI

struct CommentsContainerView: View {
  var postId: Int
  var replyNamespace: Namespace.ID
  var enableReplySwipeGesture: Bool

  @State private var viewModel: ViewModel

  init(
    postId: Int,
    scrollProxy: ScrollViewProxy? = nil,
    replyNamespace: Namespace.ID,
    enableReplySwipeGesture: Bool = false
  ) {
    self.postId = postId
    _viewModel = State(
      wrappedValue: ViewModel(postId: postId)
    )
    self.replyNamespace = replyNamespace
    self.enableReplySwipeGesture = enableReplySwipeGesture
  }

  init(
    postId: Int,
    scrollProxy: ScrollViewProxy? = nil,
    viewModel: ViewModel,
    replyNamespace: Namespace.ID,
    enableReplySwipeGesture: Bool = false,
  ) {
    self.postId = postId
    _viewModel = State(wrappedValue: viewModel)
    self.replyNamespace = replyNamespace
    self.enableReplySwipeGesture = enableReplySwipeGesture
  }

  var body: some View {
    VStack {
      Text("Comments")
        .frame(maxWidth: .infinity, alignment: .leading)
        .font(SFont.sized(to: .headline, weight: .prominent))
        .padding()

      switch viewModel.state {
      case .idle, .loading:
        ProgressView()
          .padding()
          .frame(maxWidth: .infinity)
          #if os(macOS)
            .controlSize(.small)
          #endif
      case .loaded(let comments):
        VStack(spacing: 0) {
          ForEach(
            comments.filter {
              $0.commentId != viewModel.respondingToComment?.commentId
            }
          ) { comment in
            CommentView(
              comment: comment,
              replyToComment: viewModel.respondingToComment?.commentId,
              onToggleLike: { comment in
                Task { await viewModel.toggleLike(for: comment) }
              },
              onDelete: { comment in
                Task { await viewModel.deleteComment(comment) }
              },
              onCommentReply: { comment in
                withAnimation {
                  viewModel.stageCommentReply(to: comment)
                }
              },
              enableReplySwipeGesture: enableReplySwipeGesture,
              replyNamespace: replyNamespace,
            )
            .sensoryFeedback(
              .impact,
              trigger: viewModel.respondingToComment?.commentId
            )
          }
          .allowsHitTesting(viewModel.respondingToComment == nil)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .overlay(alignment: .top) {
          if comments.isEmpty {
            NoCommentsView()
          }
        }
      case .failed(let error):
        ErrorScreen(
          errorString: error.localizedDescription,
          source: "CommentsView",
          onRetry: { Task { await viewModel.loadComments() } }
        )
      }
    }
    .blur(
      radius: viewModel.respondingToComment != nil ? 6 : 0
    )
    .frame(maxWidth: .infinity, minHeight: 400, alignment: .topLeading)
    .alert(
      "Error submitting comment",
      isPresented: $viewModel.showError,
      actions: {
        Button("OK") {
          viewModel.showError = false
        }
      }
    ) {
      Text(
        viewModel.errorMessage
          ?? "An error occurred while submitting your comment."
      )
    }
    .onOpenURL { url in
      return
    }
  }
}

#Preview {
  @Previewable @Namespace var namespace

  let mockViewModel = CommentsContainerView.ViewModel(
    postId: 1,
    service: MockCommentService(),
  )


  NavigationStack {
    CommentsContainerView(
      postId: 1,
      viewModel: mockViewModel,
      replyNamespace: namespace
    )
    .environment(AuthManager())
  }
}

#Preview("Loading") {
  @Previewable @Namespace var namespace

  let mockViewModel = CommentsContainerView.ViewModel(
    postId: 1,
    service: MockCommentService_Loading(),
  )


  CommentsContainerView(
    postId: 1,
    viewModel: mockViewModel,
    replyNamespace: namespace,
  )
  .environment(AuthManager())
}

#Preview("No Comments") {
  @Previewable @Namespace var namespace

  let mockViewModel = CommentsContainerView.ViewModel(
    postId: 1,
    service: MockCommentService_Empty(),
  )


  CommentsContainerView(
    postId: 1,
    viewModel: mockViewModel,
    replyNamespace: namespace,
  )
  .environment(AuthManager())
}

#Preview("Error") {
  @Previewable @Namespace var namespace

  let mockViewModel = CommentsContainerView.ViewModel(
    postId: 1,
    service: MockCommentService_Error()
  )


  CommentsContainerView(
    postId: 1,
    viewModel: mockViewModel,
    replyNamespace: namespace,
  )
  .environment(AuthManager())
}

#Preview("nested comments") {
  @Previewable @Namespace var namespace

  let mockViewModel = CommentsContainerView.ViewModel(
    postId: 3,
    service: MockCommentService(),
  )


  NavigationStack {
    CommentsContainerView(
      postId: 3,
      viewModel: mockViewModel,
      replyNamespace: namespace,
    )
    .environment(AuthManager())
  }
}
