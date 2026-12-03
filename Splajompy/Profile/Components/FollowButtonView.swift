import SwiftUI

struct FollowButtonView: View {
  var user: User

  @State private var isLoading: Bool = false
  @State private var isError: Bool = false

  var body: some View {
    Button {
      toggleFollowing()
    } label: {
      Text(user.isFollowing ? "Unfollow" : "Follow")
        .font(SFont.sized(to: .body, weight: .bold))
        .frame(maxWidth: .infinity)
        .opacity(isLoading ? 0 : 1)
        .overlay {
          ProgressView()
            .opacity(isLoading ? 1 : 0)
        }
    }
    .alert("Oops!", isPresented: $isError) {
      Button("OK") {}
    } message: {
      Text("Something went wrong...")
    }
    .modify {
      if #available(iOS 26, macOS 26, *) {
        if user.isFollowing {
          $0.buttonStyle(.glass)
        } else {
          $0.buttonStyle(.glassProminent)
        }
      } else {
        if user.isFollowing {
          $0.buttonStyle(.bordered)
        } else {
          $0.buttonStyle(.borderedProminent)
        }
      }
    }
    #if os(macOS)
      .controlSize(.large)
    #endif
  }

  private func toggleFollowing() {
    guard isLoading == false else { return }

    Task {
      isLoading = true
      defer {
        isLoading = false
      }

      let result = await ProfileService.toggleFollowing(
        userId: user.id,
        isFollowing: user.isFollowing
      )

      switch result {
      case .success(_):
        user.isFollowing.toggle()
      case .failure(let failure):
        self.isError = true
        print("failure: \(failure.localizedDescription)")
      }
    }
  }
}

#Preview {
  FollowButtonView(user: User.init(from: Mocks.testUser1))
}
