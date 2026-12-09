import Foundation
import SwiftData

struct BasicPost: Decodable, Equatable {
  let postId: Int
  let userId: Int
  let text: String?
  let createdAt: Date
  let facets: [FacetDTO]?
  var visibility: VisibilityType = .everyone

  var richContent: AttributedString? {
    guard let text, !text.isEmpty else { return nil }

    // TODO: the null coalescing here is dumb
    let markdown = generateAttributedStringUsingFacets(
      text,
      facets: self.facets ?? []
    )

    do {
      return try AttributedString(
        markdown: markdown,
        options: AttributedString.MarkdownParsingOptions(
          interpretedSyntax: .inlineOnlyPreservingWhitespace
        )
      )
    } catch {
      return AttributedString(text)
    }
  }
}

struct RelevantLikeDTO: Decodable, Equatable {
  let username: String
  let userId: Int
}

@Model class RelevantLike {
  var username: String
  var userId: Int

  init(
    username: String,
    userId: Int,
  ) {
    self.username = username
    self.userId = userId
  }

  init(from relevantLike: RelevantLikeDTO) {
    self.username = relevantLike.username
    self.userId = relevantLike.userId
  }
}

struct PostDTO: Decodable {
  var post: BasicPost
  var user: PublicUserDTO
  var isLiked: Bool
  var commentCount: Int
  var images: [ImageDTO]?
  var relevantLikes: [RelevantLikeDTO]
  var hasOtherLikes: Bool
  var poll: PollDTO?
  var isPinned: Bool
}

@Model
class Post {
  @Attribute(.unique) var id: Int
  var userId: Int
  var text: String?
  var createdAt: Date
  @Relationship(deleteRule: .cascade, inverse: \Facet.post)
  var facets: [Facet]?
  var richContent: AttributedString?
  var user: PublicUser
  var isLiked: Bool
  var commentCount: Int
  var images: [ImageModel]?
  var relevantLikes: [RelevantLike]
  var hasOtherLikes: Bool
  var poll: Poll?
  var isPinned: Bool

  init(from post: PostDTO) {
    self.id = post.post.postId
    self.userId = post.user.id
    self.text = post.post.text
    self.createdAt = post.post.createdAt
    self.facets = post.post.facets?.map { Facet(from: $0) }
    self.richContent = post.post.richContent
    self.user = PublicUser(from: post.user)
    self.isLiked = post.isLiked
    self.commentCount = post.commentCount
    self.images = post.images?.map { ImageModel(from: $0) }
    self.relevantLikes = post.relevantLikes.map { RelevantLike(from: $0) }
    self.hasOtherLikes = post.hasOtherLikes
    if let poll = post.poll {
      self.poll = Poll(from: poll)
    }
    self.isPinned = post.isPinned
  }

  static func predicate(postId: Int) -> Predicate<Post> {
    return #Predicate<Post> { post in
      post.id == postId
    }
  }
}
