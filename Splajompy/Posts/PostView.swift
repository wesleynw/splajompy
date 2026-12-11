import PostHog
import SwiftData
import SwiftUI

struct PostView: View {
  var post: Post
  var showAuthor: Bool = true
  var isStandalone: Bool = false

  @State private var isPresentingCommentsSheet: Bool = false

  @Environment(\.modelContext) var context: ModelContext

  var body: some View {
    Group {
      if isStandalone {
        postContent
      } else {
        NavigationLink(value: Route.post(id: post.id)) {
          postContent
        }
        .buttonStyle(.plain)
      }
    }
    .sheet(isPresented: $isPresentingCommentsSheet) {
      CommentsSheetView(postId: post.id)
        .postHogScreenView()
    }
  }

  private var postContent: some View {
    VStack {
      Divider()
        .padding(.bottom, 4)

      VStack(alignment: .leading, spacing: 10) {
        if showAuthor {
          authorHeader
        }

        if post.isPinned && !showAuthor {
          pinnedIndicator
        }

        postTextContent
        postImages
        postPoll
        relevantLikes
        postFooter

      }
      .padding(.vertical, 8)

      Divider()
    }
    .contentShape(Rectangle())
    .animation(.easeInOut(duration: 0.3), value: post.isPinned)
    .safeAreaPadding(.horizontal, 16)
  }

  private var authorHeader: some View {
    HStack(alignment: .top) {
      NavigationLink(
        value: Route.profile(
          id: String(post.user.id),
          username: post.user.username
        )
      ) {
        VStack(alignment: .leading, spacing: 2) {
          if post.user.username == "ads" {
            HStack {
              Image(systemName: "medal")
              Text("Sponsored")
                .font(.subheadline)
                .fontWeight(.semibold)
            }
          } else {
            ProfileDisplayNameView(user: post.user, largeTitle: true)
          }
        }
      }
    }
    .buttonStyle(.plain)
  }

  private var pinnedIndicator: some View {
    HStack {
      Image(systemName: "pin.fill")
        .font(.callout)
        .foregroundStyle(.secondary)
      Text("Pinned")
        .font(.callout)
        .fontWeight(.semibold)
        .foregroundStyle(.secondary)
      Spacer()
    }
    .transition(.opacity)
  }

  @ViewBuilder
  private var postTextContent: some View {
    if let content = post.richContent {
      Text(content)
        .tint(.accent)  // needed for mentions/links on macos
        .lineLimit(nil)
        // this is kind of a hack, for some reason the gallery keeps taking up extra space
        .fixedSize(horizontal: false, vertical: true)
    }
  }

  @ViewBuilder
  private var postImages: some View {
    if let images = post.images, !images.isEmpty {
      ImageGallery(images: images)
    }
  }

  @ViewBuilder
  private var postPoll: some View {
    if let poll = post.poll {
      PollView(
        poll: poll,
        authorId: post.user.id,
        onVote: { option in
          Task {
            // optimistic update
            if let poll = post.poll, poll.options.count > option {
              post.poll?.voteTotal += 1
              post.poll?.options[option].voteTotal += 1
              post.poll?.currentUserVote = option

              let result = await PostService.voteOnPostPoll(
                postId: post.id,
                optionIndex: option
              )

              // don't catastrophically fail
              if case .failure(_) = result {
                // revert update
                post.poll?.voteTotal -= 1
                post.poll?.options[option].voteTotal -= 1
                post.poll?.currentUserVote = nil
              }
            }
          }
        }
      )
    }
  }

  private var relevantLikes: some View {
    RelevantLikeView(
      relevantLikes: post.relevantLikes,
      hasOtherLikes: post.hasOtherLikes
    )
    .transition(.opacity)
  }

  private var postFooter: some View {
    HStack(alignment: .center) {
      TimelineView(.periodic(from: .now, by: 5)) { _ in
        Text(
          post.createdAt
            .formatted(.relative(presentation: .named))
        )
        .font(SFont.sized(to: .callout, weight: .bold))
        .foregroundStyle(.gray)
      }

      Spacer()

      postMenu
    }
  }

  @ViewBuilder
  private var postMenu: some View {
    HStack {
      if !isStandalone {
        PostActionMenu(
          post: post,
          showAuthor: showAuthor,
          onPostDeleted: {
            context.delete(post)  // TODO: verify that this works
          }
        ) {
          Image(systemName: "ellipsis")
            .font(.system(size: 22))
            .frame(width: 48, height: 40)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)

        Divider()
          .padding(.vertical, 5)
          .padding(.horizontal, 4)
      }

      if !isStandalone {
        #if os(iOS)
          Button(action: {
            isPresentingCommentsSheet = true
          }) {
            ZStack {
              Image(systemName: "bubble.middle.bottom")
                .font(.system(size: 22))
                .frame(width: 48, height: 40)

              if post.commentCount > 0 {
                Text(post.commentCount > 9 ? "9+" : "\(post.commentCount)")
                  .font(SFont.sized(to: .callout, weight: .bold))
                  .padding(.bottom, 4)
              }
            }
          }
          .buttonStyle(.plain)
          .sensoryFeedback(.impact, trigger: isPresentingCommentsSheet)
        #else
          NavigationLink(value: Route.post(id: post.id)) {
            ZStack {
              Image(systemName: "bubble.middle.bottom")
                .font(.system(size: 22))
                .frame(width: 48, height: 40)

              if post.commentCount > 0 {
                Text(post.commentCount > 9 ? "9+" : "\(post.commentCount)")
                  .font(SFont.sized(to: .callout, weight: .bold))
                  .padding(.bottom, 4)
              }
            }
          }
          .buttonStyle(.plain)
        #endif

        Divider()
          .padding(.vertical, 5)
          .padding(.horizontal, 4)
      }

      LikeButtonView(post: post)
    }
    .frame(height: 35)
  }

}

#Preview {
  let post = PostDTO(
    post: BasicPost(
      postId: 123,
      userId: 456,
      text:
        "Weclome to Splajompy!",
      createdAt: Date(),
      facets: nil
    ),
    user: PublicUserDTO(
      userId: 456,
      username: "wesley",
      createdAt: Date(),
      name: "Wesley",
      displayProperties: UserDisplayProperties(fontChoiceId: 1)
    ),
    isLiked: false,
    commentCount: 10,
    relevantLikes: [],
    hasOtherLikes: false,
    isPinned: false
  )

  NavigationStack {
    PostView(post: Post(from: post))
      .environment(AuthManager())
  }
}
