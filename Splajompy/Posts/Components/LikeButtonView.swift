import PostHog
import SwiftUI

struct LikeButtonView: View {
  var post: Post

  var body: some View {
    Button {
      PostHogSDK.shared.capture(post.isLiked ? "post_unlike" : "post_like")
    } label: {
      Image(systemName: post.isLiked ? "heart.fill" : "heart")
        .font(.system(size: 22))
        .foregroundStyle(
          post.isLiked ? Color.red.gradient : Color.primary.gradient
        )
        .frame(width: 50, height: 40)
        .contentShape(.rect)
        .scaleEffect(post.isLiked ? 1.1 : 1.0)
        .animation(
          .spring(response: 0.4, dampingFraction: 0.6, blendDuration: 0),
          value: post.isLiked
        )
    }
    .buttonStyle(.plain)
    .sensoryFeedback(.impact, trigger: post.isLiked)
  }

  func toggleLike() {
    // TODO: api call
    post.isLiked.toggle()
  }
}
