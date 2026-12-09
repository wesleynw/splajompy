import Foundation
import SwiftData

enum OrderedPostListType: Codable, Equatable {
  case all
  case friends
  case mutuals
  case user(Int)
}

@Model class OrderedPostList {
  var variety: OrderedPostListType
  var posts: [Post]

  init(variety: OrderedPostListType, posts: [Post]) {
    self.variety = variety
    self.posts = posts
  }

  static func predicate(listType: OrderedPostListType) -> Predicate<
    OrderedPostList
  > {
    return #Predicate<OrderedPostList> { list in
      list.variety == listType
    }
  }
}
