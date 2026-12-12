import PostHog
import SwiftUI

enum WrappedPage {
  case intro
  case activity
  case weeklyActivity
  case lengthComparison
  case mostLikedPost
  case controversialPoll
  case slice
  case favoriteUsers
  case totalWordCount
  case end
}

@available(macOS, unavailable)
struct WrappedIntroView: View {
  @State private var path: [WrappedPage] = []
  @State private var viewModel: WrappedViewModel = WrappedViewModel()
  @AppStorage("hasViewedWrapped") private var hasViewedWrapped: Bool = false
  @Environment(\.dismiss) private var dismiss

  var body: some View {
    NavigationStack(path: $path) {
      VStack {
        Text("Welcome to your 2026 Splajompy Rejomp!")
          .fontWeight(.bold)
          .font(.title2)
          .fontDesign(.rounded)
          .multilineTextAlignment(.center)
          .padding()

        ProgressView()
          .opacity(viewModel.state.isLoading ? 1 : 0)

        #if DEBUG
          if case .loaded(let data) = viewModel.state {
            Text("Data last generated \(data.generatedUtc.ISO8601Format())")
          }
        #endif

        if case .failed(let error) = viewModel.state {
          VStack {
            Text("Error: \(error)")
              .foregroundStyle(.red)
            Button {
              Task {
                await viewModel.load()
              }
            } label: {
              Text("Retry")
                .font(SFont.sized(to: .body, weight: .bold))
            }
            .buttonStyle(.bordered)
          }
          .transition(.opacity)
        }
      }
      .animation(.default, value: viewModel.state.isLoading)
      .task {
        await viewModel.load()
      }
      .frame(maxHeight: .infinity)
      .frame(maxWidth: .infinity)
      .padding()
      .overlay(alignment: .bottom) {
        if case .loaded = viewModel.state {
          Button {
            path.append(.weeklyActivity)
          } label: {
            Text("Start")
              .frame(maxWidth: .infinity)
              .fontWeight(.bold)
          }
          .padding()
          .controlSize(.large)
          .modify {
            if #available(iOS 26, *) {
              $0.buttonStyle(.glassProminent)
            } else {
              $0.buttonStyle(.borderedProminent)
            }
          }

        } else {
          Button {
            path.append(.weeklyActivity)
          } label: {
            Text("Start")
              .frame(maxWidth: .infinity)
              .fontWeight(.bold)
          }
          .controlSize(.large)
          .modify {
            if #available(iOS 26, *) {
              $0.buttonStyle(.glassProminent)
            } else {
              $0.buttonStyle(.borderedProminent)
            }
          }
          .disabled(true)
          .padding()
        }
      }
      .navigationDestination(for: WrappedPage.self) { selection in
        destinationView(for: selection)
      }
      .toolbar {
        ToolbarItem(placement: .topBarTrailing) {
          if #available(iOS 26.0, *) {
            Button(role: .close, action: { dismiss() })
          } else {
            Button {
              dismiss()
            } label: {
              Image(systemName: "xmark.circle.fill")
                .opacity(0.8)
            }
            .buttonStyle(.plain)
          }
        }
      }
    }
    .task {
      DispatchQueue.main.asyncAfter(deadline: .now() + 1) {
        hasViewedWrapped = true
      }
    }
    .postHogScreenView()
  }

  @ViewBuilder
  private func destinationView(for page: WrappedPage) -> some View {
    switch viewModel.state {
    case .loaded(let data):
      switch page {
      case .weeklyActivity:
        WrappedActivityView(data: data, onContinue: { path.append(.activity) })
          .closeToolbar(onDismiss: dismiss.callAsFunction)
          .postHogScreenView()
      case .activity:
        WrappedActivityView(
          data: data,
          onContinue: { path.append(.mostLikedPost) }
        )
        .closeToolbar(onDismiss: dismiss.callAsFunction)
        .postHogScreenView()
      case .slice:
        UserProportionRing(data: data, onContinue: { path.append(.end) })
          .closeToolbar(onDismiss: dismiss.callAsFunction)
          .postHogScreenView()
      case .lengthComparison:
        LengthComparisonView(
          data: data,
          onContinue: { path.append(.totalWordCount) }
        )
        .closeToolbar(onDismiss: dismiss.callAsFunction)
        .postHogScreenView()
      case .totalWordCount:
        TotalWordCountView(
          data: data,
          onContinue: {
            if !data.favoriteUsers.isEmpty {
              path.append(.favoriteUsers)
            } else if data.sliceData.percent > 1 {
              path.append(.slice)
            } else {
              path.append(.end)
            }
          }
        )
        .closeToolbar(onDismiss: dismiss.callAsFunction)
        .postHogScreenView()
      case .mostLikedPost:
        MostLikedPostView(
          data: data,
          onContinue: {
            if data.controversialPoll != nil {
              path.append(.controversialPoll)
            } else {
              path.append(.lengthComparison)
            }
          }
        )
        .closeToolbar(onDismiss: dismiss.callAsFunction)
        .postHogScreenView()
      case .controversialPoll:
        ControversialPollView(
          data: data,
          onContinue: { path.append(.lengthComparison) }
        )
        .closeToolbar(onDismiss: dismiss.callAsFunction)
        .postHogScreenView()
      case .favoriteUsers:
        FavoriteUsersView(
          data: data,
          onContinue: {
            if data.sliceData.percent > 2 {
              path.append(.slice)
            } else {
              path.append(.end)
            }
          }
        )
        .closeToolbar(onDismiss: dismiss.callAsFunction)
        .postHogScreenView()
      case .intro:
        WrappedIntroView()
      case .end:
        EndView()
          .closeToolbar(onDismiss: dismiss.callAsFunction)
          .postHogScreenView()
      }
    default:
      ProgressView()
    }
  }
}

@available(macOS, unavailable)
struct CloseToolbarModifier: ViewModifier {
  let onDismiss: () -> Void

  func body(content: Content) -> some View {
    content.toolbar {
      ToolbarItem(placement: .topBarTrailing) {
        if #available(iOS 26.0, *) {
          Button(role: .close, action: onDismiss)
        } else {
          Button(action: onDismiss) {
            Image(systemName: "xmark.circle.fill")
              .opacity(0.8)
          }
          .buttonStyle(.plain)
        }
      }
    }
  }
}

extension View {
  @available(macOS, unavailable)
  func closeToolbar(onDismiss: @escaping () -> Void) -> some View {
    modifier(CloseToolbarModifier(onDismiss: onDismiss))
  }
}
