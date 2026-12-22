import SwiftUI

enum PageTitlePlacement {
  case leading
  case center
}

struct PageTitle: ViewModifier {
  let title: String
  let placement: PageTitlePlacement
  let font: Font
  let isVisible: Bool

  private var toolbarPlacement: ToolbarItemPlacement {
    #if os(macOS)
      .navigation
    #else
      placement == .center || fillsPrincipal ? .principal : .topBarLeading
    #endif
  }

  // ios 26+ shit. it truncates .topBarLeading
  // so need to use .principal but justify to the left
  private var fillsPrincipal: Bool {
    guard placement == .leading else { return false }
    if #available(iOS 26, *) { return true }
    return false
  }

  func body(content: Content) -> some View {
    content
      #if os(iOS)
        .navigationBarTitleDisplayMode(.inline)
      #endif
      .toolbar {
        ToolbarItem(placement: toolbarPlacement) {
          Text(title)
            .font(font)
            #if os(macOS)
              .fixedSize()
            #else
              .lineLimit(1)
              .frame(
                maxWidth: fillsPrincipal ? .infinity : nil,
                alignment: .leading
              )
            #endif
            .opacity(isVisible ? 1 : 0)
            .animation(.easeInOut(duration: 0.2), value: isVisible)
        }
        .hideSharedBackgroundIfAvailable()
      }
  }
}
