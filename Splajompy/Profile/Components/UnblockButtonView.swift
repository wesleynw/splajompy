import SwiftUI

struct UnblockButtonView: View {
  var user: User

  @State private var isError: Bool = false

  var body: some View {
    Button {
      Task {
        await unblockUser()
      }
    } label: {
      Text("Unblock")
        .font(SFont.sized(to: .body, weight: .bold))
        .frame(maxWidth: .infinity)
        .foregroundStyle(.red.opacity(0.7))
    }
    .alert("Oops!", isPresented: $isError) {
      Button("OK") {}
    } message: {
      Text("Something went wrong...")
    }
    #if os(macOS)
      .controlSize(.large)
    #endif
    .buttonStyle(.bordered)
  }

  private func unblockUser() async {
    let result = await ProfileService.toggleBlocking(
      userId: user.id,
      isBlocking: user.isBlocking
    )

    switch result {
    case .success(_):
      user.isBlocking.toggle()
    case .failure(_):
      isError = true
    }
  }
}

#Preview {
  UnblockButtonView(user: User.init(from: Mocks.testUser1))
}
