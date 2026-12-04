import PostHog
import SwiftUI

struct AppearanceSwitcher: View {
  @AppStorage("meme_onion_style") var onionStyle: Int = 0
  @AppStorage("meme_pickles_included") var picklesIncluded: Bool = true
  @AppStorage("meme_sauce_amount") var sauceAmount: Int = 1

  @AppStorage("appearance_mode") var appearanceMode: String = "Automatic"
  @AppStorage("comment_sort_order") private var commentSortOrder: String =
    "Newest First"
  @AppStorage("image_layout_preference") private var imageLayoutPreference: ImageLayoutPreference =
    .carousel

  @AppStorage("caught_up_enabled") private var isCaughtUpFeedEnabled: Bool =
    false

  @State private var isPresentingImagePickerView: Bool = false

  let options = ["Automatic", "Light", "Dark"]

  var body: some View {
    Form {
      appearanceSections
    }
    #if os(iOS)
      .sheet(isPresented: $isPresentingImagePickerView) {
        ImageLayoutOnboardingView(
          onComplete: { isPresentingImagePickerView = false },
          preference: $imageLayoutPreference
        )
        .postHogScreenView()
        .interactiveDismissDisabled()
      }
    #endif
    .formStyle(.grouped)
    .modify {
      #if os(iOS)
        $0.pageTitle("Appearance")
      #endif
    }
  }

  @ViewBuilder
  private var appearanceSections: some View {
    Section {
      Picker("Appearance", selection: $appearanceMode) {
        ForEach(options, id: \.self) { option in
          Text(option).tag(option)
        }
      }
    }

    Section {
      Picker("Comment Sort", selection: $commentSortOrder) {
        Text("Newest First").tag("Newest First")
        Text("Oldest First").tag("Oldest First")
      }
    }

    Section {
      Toggle(
        "\"You're all caught up\"",
        isOn: $isCaughtUpFeedEnabled
      )
    } footer: {
      Text(
        "Shows a banner while scrolling when you've seen all new posts in the last week."
      )
    }
    .onChange(of: isCaughtUpFeedEnabled) { _, _ in
      NotificationCenter.default.post(name: .userRefreshingFeed, object: nil)
      PostHogSDK.shared.capture(
        "caught_up_feature",
        properties: ["enabled": isCaughtUpFeedEnabled]
      )
    }

    #if os(iOS)
      Section {
        Button {
          isPresentingImagePickerView = true
        } label: {
          Label("Image Layout", systemImage: "photo.on.rectangle")
        }
      }
    #endif

    Section {
      Picker("Onion Style", selection: $onionStyle) {
        Text("Grilled").tag(0)
        Text("Normal").tag(1)
      }

      Toggle(isOn: $picklesIncluded) {
        Text("Pickles")
      }

      Stepper(
        "Splajompy Sauce: \(sauceAmount)",
        onIncrement: { sauceAmount += 1 },
        onDecrement: { if sauceAmount > 0 { sauceAmount -= 1 } },
      )
    }
  }
}

#Preview {
  NavigationStack {
    AppearanceSwitcher()
  }
}
