import SwiftUI

struct UserEditorView: View {
  var user: User

  @State private var isError: Bool = false
  @State private var name: String
  @State private var bio: String
  @State private var isShowingFontPicker: Bool = false
  @State private var displayNameFont: ProfileFontChoiceEnum

  @Environment(\.dismiss) var dismiss

  init(user: User) {
    self.user = user
    self.name = user.name ?? ""
    self.bio = user.bio
    if let fontId = user.displayProperties?.fontChoiceId {
      self._displayNameFont = State(
        initialValue:
          ProfileFontChoiceEnum(rawValue: fontId) ?? .largeTitle2
      )
    } else {
      self._displayNameFont = State(initialValue: .largeTitle2)
    }
  }

  var body: some View {
    NavigationStack {
      ScrollView {
        TextField("Name", text: $name)
          .textFieldStyle(.plain)
          .lineLimit(1)
          .padding()
          .background {
            RoundedRectangle(cornerRadius: 10)
              .stroke(.primary.quaternary)
          }

        Text("\(name.count)/25")
          .font(.subheadline)
          .foregroundStyle(
            name.count > 25
              ? Color.red.opacity(0.7) : Color.primary.opacity(0.7)
          )
          .frame(maxWidth: .infinity, alignment: .trailing)

        Button {
          isShowingFontPicker = true
        } label: {
          HStack {
            Image(systemName: "textformat")
            Text("Font Style")
          }
        }
        .controlSize(.large)
        .padding(.vertical, 5)
        .modify {
          if #available(iOS 26, macOS 26, *) {
            $0.buttonStyle(.glass)
          } else {
            $0.buttonStyle(.bordered)
          }
        }
        #if os(macOS)
          .popover(isPresented: $isShowingFontPicker) {
            ProfileDisplayNameFontPickerMacOs(
              displayName: name,
              displayNameFont: $displayNameFont
            )
          }
        #endif
        .frame(maxWidth: .infinity, alignment: .leading)
        .disabled(name.isEmpty)

        TextField("Bio", text: $bio, axis: .vertical)
          .textFieldStyle(.plain)
          .lineLimit(5...10)
          .padding()
          .background {
            RoundedRectangle(cornerRadius: 10)
              .stroke(.primary.quaternary)
          }

        Text("\(bio.count)/400")
          .font(.subheadline)
          .foregroundStyle(
            bio.count > 400
              ? Color.red.opacity(0.7) : Color.primary.opacity(0.7)
          )
          .frame(maxWidth: .infinity, alignment: .trailing)
      }
      .alert("Oops!", isPresented: $isError) {
        Button("OK") {}
      } message: {
        Text("Something went wrong...")
      }
      .padding()
      .pageTitle("Edit Profile")
      #if os(iOS)
        .sheet(isPresented: $isShowingFontPicker) {
          ProfileDisplayNameFontPicker(
            displayName: name,
            displayNameFont: displayNameFont,
            onChange: { newFont in displayNameFont = newFont }
          )
        }
      #endif
      .toolbar {
        ToolbarItem(placement: .cancellationAction) {
          if #available(iOS 26.0, macOS 26, *) {
            #if os(iOS)
              Button(role: .close) {
                dismiss()
              }
            #else
              Button {
                dismiss()
              } label: {
                Text("Cancel")
                  .font(SFont.sized(to: .body, weight: .bold))
              }
              .controlSize(.large)
              .buttonStyle(.glass)
            #endif
          } else {
            Button("Cancel") {
              dismiss()
            }
          }
        }

        ToolbarItem(placement: .confirmationAction) {
          if #available(iOS 26, macOS 26, *) {
            Button(role: .confirm) {
              Task {
                await updateProfile()
              }
            } label: {
              Label("Save", systemImage: "checkmark")
                .font(SFont.sized(to: .body, weight: .bold))
                #if os(iOS)
                  .labelStyle(.iconOnly)
                #else
                  .labelStyle(.titleOnly)
                #endif
            }
            .buttonStyle(.glassProminent)
            .controlSize(.large)
            .disabled(name.count > 25 || bio.count > 400)
          } else {
            Button("Done") {
              Task {
                await updateProfile()
              }
              dismiss()
            }
            .disabled(name.count > 25 || bio.count > 400)
          }
        }
      }
    }
  }

  private func updateProfile() async {
    let trimmedName = name.trimmingCharacters(in: .whitespacesAndNewlines)
    let trimmedBio = bio.trimmingCharacters(in: .whitespacesAndNewlines)

    let result = await UserStore.updateProfile(
      name: trimmedName,
      bio: trimmedBio,
      displayProperties: UserDisplayProperties(
        fontChoiceId: displayNameFont.rawValue
      )
    )

    switch result {
    case .success(_):
      user.name = trimmedName
      user.bio = trimmedBio
      user.displayProperties = UserDisplayProperties(
        fontChoiceId: displayNameFont.rawValue
      )
      dismiss()
    case .failure(_):
      isError = true
    }
  }
}
