import Foundation
import SwiftData

struct UserDisplayProperties: Codable, Equatable {
  let fontChoiceId: Int?
}

struct CurrentUserModel: Codable {
  let userId: Int
  let email: String
  let username: String
  let createdAt: Date
  let name: String?
}

struct PublicUserDTO: Decodable, Identifiable, Equatable {
  let userId: Int
  let username: String
  let createdAt: Date
  let name: String?
  let displayProperties: UserDisplayProperties?
  let isFriend: Bool?

  var id: Int { userId }

  init(
    userId: Int,
    username: String,
    createdAt: Date,
    name: String?,
    displayProperties: UserDisplayProperties?,
    isFriend: Bool? = nil
  ) {
    self.userId = userId
    self.username = username
    self.createdAt = createdAt
    self.name = name
    self.displayProperties = displayProperties
    self.isFriend = isFriend
  }

  init(from detailedUser: UserDTO) {
    self.userId = detailedUser.userId
    self.username = detailedUser.username
    self.createdAt = detailedUser.createdAt
    self.name = detailedUser.name
    self.displayProperties = detailedUser.displayProperties
    self.isFriend = detailedUser.isFriend
  }

  init(from user: User) {
    self.init(
      userId: user.id,
      username: user.username,
      createdAt: user.createdAt,
      name: user.name,
      displayProperties: user.displayProperties
    )
  }
}

@Model class PublicUser {
  var id: Int
  var username: String
  var createdAt: Date
  var name: String?
  var displayProperties: UserDisplayProperties?
  
  init(from dto: PublicUserDTO) {
    self.id = dto.userId
    self.username = dto.username
    self.createdAt = dto.createdAt
    self.name = dto.name
    self.displayProperties = dto.displayProperties
  }
  
  init(from user: User) {
    self.id = user.id
    self.username = user.username
    self.createdAt = user.createdAt
    self.name = user.name
    self.displayProperties = user.displayProperties
  }
}

struct PaginatedUserList: Decodable, Sendable {
  let users: [UserDTO]
  let nextCursor: Date?
}

struct ImageDTO: Decodable, Equatable {
  let imageId: Int
  let height: Int
  let width: Int
  let imageBlobUrl: String
  let displayOrder: Int
}

@Model class ImageModel {
  @Attribute(.unique) var id: Int
  var height: Int
  var width: Int
  var url: String
  var displayOrder: Int

  init(from dto: ImageDTO) {
    self.id = dto.imageId
    self.height = dto.height
    self.width = dto.width
    self.url = dto.imageBlobUrl
    self.displayOrder = dto.displayOrder
  }
}

struct FacetDTO: Decodable {
  let type: String
  let userId: Int
  let indexStart: Int
  let indexEnd: Int
}

@Model class Facet {
  var type: String
  var userId: Int
  var indexStart: Int
  var indexEnd: Int
  
  var post: Post?
  
  init(from dto: FacetDTO) {
    self.type = dto.type
    self.userId = dto.userId
    self.indexStart = dto.indexStart
    self.indexEnd = dto.indexEnd
  }
}

// For sane string replacement when inserting mentions, sort facets such that facets that occur at the end of the post text are processed first.
extension FacetDTO: Comparable {
  static func < (lhs: FacetDTO, rhs: FacetDTO) -> Bool {
    return lhs.indexStart > rhs.indexStart
  }
}

struct PollCreationRequest: Encodable {
  let title: String
  let options: [String]
}

struct PollDTO: Decodable {
  let title: String
  var voteTotal: Int
  var currentUserVote: Int?
  var options: [PollOptionDTO]
}

@Model class Poll {
  var title: String
  var voteTotal: Int
  var currentUserVote: Int?
  var options: [PollOption]

  init(from dto: PollDTO) {
    self.title = dto.title
    self.voteTotal = dto.voteTotal
    self.currentUserVote = dto.currentUserVote
    self.options = dto.options.map(PollOption.init)
  }
}

struct PollOptionDTO: Decodable {
  let title: String
  var voteTotal: Int
}

@Model class PollOption {
  var title: String
  var voteTotal: Int

  init(from pollOption: PollOptionDTO) {
    self.title = pollOption.title
    self.voteTotal = pollOption.voteTotal
  }
}

struct AppStatistics: Decodable {
  let totalPosts: Int
  let totalComments: Int
  let totalLikes: Int
  let totalFollows: Int
  let totalUsers: Int
  let totalNotifications: Int
}

enum VisibilityType: Int, Decodable, Identifiable, CaseIterable, Equatable {
  case everyone = 0
  case friends = 1

  var id: Int { rawValue }
}

struct DetailedComment: Identifiable, Decodable, Equatable {
  let commentId: Int
  let postId: Int
  let userId: Int
  let text: String
  let createdAt: Date
  let user: PublicUserDTO
  let facets: [FacetDTO]?
  let images: [ImageDTO]?
  var isLiked: Bool
  var children: [DetailedComment]?
  var parentCommentId: Int?

  var id: Int { commentId }

  var richContent: AttributedString {
    let markdown = generateAttributedStringUsingFacets(
      text,
      facets: facets ?? []
    )

    let options = AttributedString.MarkdownParsingOptions(
      interpretedSyntax: .inlineOnlyPreservingWhitespace
    )
    return (try? AttributedString(markdown: markdown, options: options))
      ?? AttributedString(text)
  }
}
