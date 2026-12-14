import SwiftUI

struct PostActionMenu<MenuLabel: View>: View {
  let post: Post?
  var showAuthor: Bool
  /// Called after the post is successfully deleted (e.g. to dismiss a detail screen).
  var onPostDeleted: (() -> Void)?
  var onPostPinned: (() -> Void)?
  var onPostUnpinned: (() -> Void)?
  @ViewBuilder var label: () -> MenuLabel

  @State private var isReporting = false
  @State private var showReportAlert = false
  @State private var showDeleteConfirmation = false
  @Environment(AuthManager.self) private var authManager
  @Environment(PostCache.self) private var postCache

  var body: some View {
    Menu {
      if let post, let currentUser = authManager.currentUser {
        if currentUser.userId == post.user.userId {
          if !showAuthor {
            if post.isPinned {
              Button(action: {
                if let unpin = onPostUnpinned {  // TODO: bad
                  unpin()
                }
              }) {
                Label("Unpin", systemImage: "pin.slash")
              }
            } else {
              Button(action: {
                if let pin = onPostPinned {  // TODO: bad
                  pin()
                }
              }) {
                Label("Pin", systemImage: "pin")
              }
            }
          }

          Button(
            role: .destructive,
            action: { showDeleteConfirmation = true }
          ) {
            Label("Delete", systemImage: "trash")
              .foregroundStyle(.red)
          }
        } else {
          Button(
            role: .destructive,
            action: {
              Task {
                isReporting = true
                let _ = await PostService().reportPost(
                  postId: post.id
                )
                isReporting = false
                showReportAlert = true
              }
            }
          ) {
            if isReporting {
              HStack {
                Text("Reporting...")
                Spacer()
                ProgressView()
              }
            } else {
              Label("Report", systemImage: "exclamationmark.triangle")
                .foregroundStyle(.red)
            }
          }
          .disabled(isReporting)
        }
      }
    } label: {
      label()
    }
    .disabled(post == nil)
    .alert("Post Reported", isPresented: $showReportAlert) {
      Button("OK") {}
    } message: {
      Text("Thanks. A notification has been sent to the developer.")
    }
    .alert(
      "Are you sure you want to delete this post?",
      isPresented: $showDeleteConfirmation,
    ) {
      Button("Delete", role: .destructive) {
        guard let post else { return }
        Task {
          if await postCache.delete(post) {
            onPostDeleted?()
          }
        }
      }
      Button("Cancel", role: .cancel) {}
    }
  }
}
