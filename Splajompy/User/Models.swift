import Foundation
import SwiftData

struct UserDTO: Decodable, Identifiable {
  let userId: Int
  let username: String
  let createdAt: Date
  var name: String?
  var bio: String
  var isFollower: Bool
  var isFollowing: Bool
  var isBlocking: Bool
  var isMuting: Bool
  var isFriend: Bool
  let mutuals: [String]
  let mutualCount: Int
  var displayProperties: UserDisplayProperties

  var id: Int { userId }
}

@Model
class User {
  @Attribute(.unique) var id: Int
  var username: String
  var createdAt: Date
  var name: String?
  var bio: String
  var isFollower: Bool
  var isFollowing: Bool
  var isBlocking: Bool
  var isMuting: Bool
  var isFriend: Bool
  var mutuals: [String]
  var mutualCount: Int
  var displayProperties: UserDisplayProperties?

  internal init(
    id: Int,
    username: String,
    createdAt: Date,
    name: String? = nil,
    bio: String,
    isFollower: Bool,
    isFollowing: Bool,
    isBlocking: Bool,
    isMuting: Bool,
    isFriend: Bool,
    mutuals: [String],
    mutualCount: Int,
    displayProperties: UserDisplayProperties,
  ) {
    self.id = id
    self.username = username
    self.createdAt = createdAt
    self.name = name
    self.bio = bio
    self.isFollower = isFollower
    self.isFollowing = isFollowing
    self.isBlocking = isBlocking
    self.isMuting = isMuting
    self.isFriend = isFriend
    self.mutuals = mutuals
    self.mutualCount = mutualCount
    self.displayProperties = displayProperties
  }

  convenience init(from user: UserDTO) {
    self.init(
      id: user.userId,
      username: user.username,
      createdAt: user.createdAt,
      name: user.name,
      bio: user.bio,
      isFollower: user.isFollower,
      isFollowing: user.isFollowing,
      isBlocking: user.isBlocking,
      isMuting: user.isMuting,
      isFriend: user.isFriend,
      mutuals: user.mutuals,
      mutualCount: user.mutualCount,
      displayProperties: user.displayProperties
    )
  }

  static func predicate(userId: Int) -> Predicate<User> {
    return #Predicate<User> { user in
      user.id == userId
    }
  }
}
