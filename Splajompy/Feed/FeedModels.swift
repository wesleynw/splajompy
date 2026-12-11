import Foundation
import SwiftData

enum OrderedPostListType: Codable, Equatable {
  case all
  case friends
  case mutuals
  case user(Int)

  var storageKey: String {
    switch self {
    case .all: return "all"
    case .friends: return "friends"
    case .mutuals: return "mutuals"
    case .user(let id): return "user_\(id)"
    }
  }
}

@Model class OrderedPostList {
  var varietyKey: String {
    self.variety.storageKey
  }
  var variety: OrderedPostListType
  var posts: [Post]

  init(variety: OrderedPostListType, posts: [Post]) {
    self.variety = variety
    self.posts = posts
  }

  static func predicate(listType: OrderedPostListType) -> Predicate<
    OrderedPostList
  > {
    let targetKey = listType.storageKey
    return #Predicate<OrderedPostList> { list in
      list.varietyKey == targetKey
    }
  }
}
