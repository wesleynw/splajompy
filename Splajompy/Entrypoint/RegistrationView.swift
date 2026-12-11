import PostHog
import SwiftUI

struct RegistrationView: View {
  @State private var viewModel = RegistrationViewModel()
  @Environment(\.dismiss) private var dismiss: DismissAction

  var body: some View {
    NavigationStack(path: $viewModel.path) {
      EmailEntryView(viewModel: $viewModel, dismiss: dismiss)
        .navigationDestination(for: OnboardingStep.self) { route in
          switch route {
          case .emailVerify:
            EmailVerifyView(viewModel: $viewModel)
              .postHogScreenView()
          case .usernameEntry:
            UsernameEntryView(viewModel: $viewModel)
              .postHogScreenView()
          case .passwordEntry:
            PasswordEntryView(viewModel: $viewModel)
              .postHogScreenView()
          }
        }
    }
    .alert(
      "Oops!",
      item: $viewModel.alertText,
      actions: { _ in Button("OK") {} },
      message: { errorStr in
        Text(errorStr)
      }
    )
  }
}
