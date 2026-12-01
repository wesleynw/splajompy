import SwiftUI

struct ProfileActionsMenu: View {
  var user: User

  @State private var isError: Bool = false

  var body: some View {
    Menu {
      if user.isBlocking {
        Button(role: .destructive) {
          Task {
            await toggleBlock()
          }
        } label: {
          Label(
            "Unblock @\(user.username)",
            systemImage: "person.fill.checkmark"
          )
        }
      } else {
        Button(role: .destructive) {
          Task {
            await toggleBlock()
          }
        } label: {
          Label(
            "Block @\(user.username)",
            systemImage: "person.fill.xmark"
          )
        }
      }

      if user.isMuting {
        Button {
          Task {
            await toggleMute()
          }
        } label: {
          Label(
            "Unmute @\(user.username)",
            systemImage: "speaker.wave.2"
          )
        }
      } else {
        Button {
          Task {
            await toggleMute()
          }
        } label: {
          Label(
            "Mute @\(user.username)",
            systemImage: "speaker.slash"
          )
          Text("Hide this person's posts.")
        }
      }
    } label: {
      Image(systemName: "ellipsis.circle")
    }
  }

  private func toggleBlock() async {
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

  private func toggleMute() async {
    let result = await ProfileService.toggleMuting(
      userId: user.id,
      isMuting: user.isMuting
    )

    switch result {
    case .success(_):
      user.isMuting.toggle()
    case .failure(_):
      isError = true
    }
  }
}

#Preview {
  ProfileActionsMenu(user: User.init(from: Mocks.testUser1))
}
