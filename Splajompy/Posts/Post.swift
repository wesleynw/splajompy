import Foundation
import SwiftUI

@MainActor @Observable
final class Post: Identifiable {
  let id: Int
  let userId: Int
  let createdAt: Date

  private(set) var text: String?
  private(set) var facets: [Facet]?
  private(set) var visibility: VisibilityType
  private(set) var richContent: AttributedString?

  var user: PublicUser
  var isLiked: Bool
  var commentCount: Int
  var images: [ImageDTO]?
  var relevantLikes: [RelevantLike]
  var hasOtherLikes: Bool
  var poll: Poll?
  var isPinned: Bool

  var isDeleted: Bool = false

  init(from dto: PostDTO) {
    self.id = dto.post.postId
    self.userId = dto.post.userId
    self.createdAt = dto.post.createdAt
    self.text = dto.post.text
    self.facets = dto.post.facets
    self.visibility = dto.post.visibility
    self.richContent = dto.post.richContent
    self.user = dto.user
    self.isLiked = dto.isLiked
    self.commentCount = dto.commentCount
    self.images = dto.images
    self.relevantLikes = dto.relevantLikes
    self.hasOtherLikes = dto.hasOtherLikes
    self.poll = dto.poll
    self.isPinned = dto.isPinned
  }

  func update(from dto: PostDTO) {
    if text != dto.post.text {
      text = dto.post.text
      facets = dto.post.facets
      richContent = dto.post.richContent
    }
    visibility = dto.post.visibility
    user = dto.user
    isLiked = dto.isLiked
    commentCount = dto.commentCount
    images = dto.images
    relevantLikes = dto.relevantLikes
    hasOtherLikes = dto.hasOtherLikes
    poll = dto.poll
    isPinned = dto.isPinned
    isDeleted = false
  }
}
