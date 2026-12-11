import SwiftUI

struct WrappedActivityView: View {
  var data: WrappedData
  var onContinue: () -> Void

  @State private var isShowingContinueButton: Bool = false
  @Namespace private var animation

  @State private var isShowingLikeCount: Bool = false
  @State private var isShowingImageCount: Bool = false
  @State private var isShowingCommentCount: Bool = false
  @State private var isShowingPostCount: Bool = false

  var body: some View {
    VStack {
      Group {
        Text("As you well know, you were up to ")
          + Text(
            "\(data.activityData.totalCount) things on Splajompy this year..."
          )
      }
      .fontWeight(.bold)
      .font(.title3)
      .multilineTextAlignment(.center)
      .task {
        try? await Task.sleep(for: Duration.seconds(4))
        isShowingCommentCount = true
      }
      .padding()

      Grid(alignment: .leading, verticalSpacing: 10) {
        if isShowingCommentCount {
          GridRow {
            Text("\(data.activityData.commentCount)")
              .gridColumnAlignment(.trailing)
            Text("comments")
          }
          .task {
            try? await Task.sleep(for: Duration.seconds(1))
            isShowingImageCount = true
          }
        }
        if isShowingImageCount {
          GridRow {
            Text("\(data.activityData.imageCount)")
              .gridColumnAlignment(.trailing)
            Text("images")
          }
          .task {
            try? await Task.sleep(for: Duration.seconds(1))
            isShowingLikeCount = true
          }
        }

        if isShowingLikeCount {
          GridRow {
            Text("\(data.activityData.likeCount)")
              .gridColumnAlignment(.trailing)
            Text("likes")
          }
          .task {
            try? await Task.sleep(for: Duration.seconds(1))
            isShowingPostCount = true
            isShowingContinueButton = true
          }
        }

        if isShowingPostCount {
          GridRow {
            Text("\(data.activityData.postCount)")
              .gridColumnAlignment(.trailing)
            Text("posts")
          }
        }
      }
      .font(.title3)
      .fontWeight(.bold)
    }
    .animation(.default, value: isShowingLikeCount)
    .animation(.default, value: isShowingImageCount)
    .animation(.default, value: isShowingCommentCount)
    .animation(.default, value: isShowingPostCount)
    .animation(.default, value: isShowingContinueButton)
    .padding()
    .frame(maxWidth: .infinity, maxHeight: .infinity)
    .safeAreaInset(edge: .bottom) {
      if isShowingContinueButton {
        Button("Continue") {
          onContinue()
        }
        .frame(maxWidth: .infinity)
        .fontWeight(.bold)
        .modify {
          if #available(iOS 26, macOS 26, *) {
            $0.buttonStyle(.glassProminent)
          } else {
            $0.buttonStyle(.borderedProminent)
          }
        }
      }
    }
  }
}

#Preview {
  WrappedActivityView(data: Mocks.wrappedData, onContinue: {})
}
