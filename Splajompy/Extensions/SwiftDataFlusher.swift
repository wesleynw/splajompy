import SwiftData
import SwiftUI

struct SwiftDataFlusher: ViewModifier {
  @Environment(\.modelContext) var context

  func body(content: Content) -> some View {
    content
      .onReceive(NotificationCenter.default.publisher(for: .userDidSignOut)) {
        _ in
        try? context.delete(model: User.self)
        try? context.delete(model: Post.self)
        try? context.delete(model: OrderedPostList.self)
      }
  }
}
