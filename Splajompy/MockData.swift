import Foundation

struct Mocks {
  static let testUser1 = UserDTO(
    userId: 1,
    username: "wesley",
    createdAt: Date(),
    name: "Wesley Weisenberger",
    bio: "iOS Developer",
    isFollower: false,
    isFollowing: true,
    isBlocking: false,
    isMuting: false,
    isFriend: false,
    mutuals: ["alice", "bob"],
    mutualCount: 2,
    isVerified: false,
    displayProperties: UserDisplayProperties(fontChoiceId: 0)
  )

  static let testUser2 = UserDTO(
    userId: 2,
    username: "johndoe",
    createdAt: Date(),
    name: "John Doe",
    bio: "iOS Developer",
    isFollower: true,
    isFollowing: true,
    isBlocking: false,
    isMuting: false,
    isFriend: false,
    mutuals: ["alice", "bob", "wesley"],
    mutualCount: 3,
    isVerified: false,
    displayProperties: UserDisplayProperties(fontChoiceId: 1)
  )

  static let testUser3 = UserDTO(
    userId: 3,
    username: "johndoe",
    createdAt: Date(),
    name: nil,
    bio: "iOS Developer",
    isFollower: true,
    isFollowing: true,
    isBlocking: false,
    isMuting: false,
    isFriend: false,
    mutuals: ["alice", "bob", "wesley"],
    mutualCount: 3,
    isVerified: false,
    displayProperties: UserDisplayProperties(fontChoiceId: 2)
  )

  static let basicUser = CurrentUserModel(
    userId: 0,
    email: "wesleynw@pmme",
    username: "Wesley",
    createdAt: Date(),
    name: "test",
  )

  static let testPublicUser1 = PublicUser(
    userId: 100,
    username: "wesley",
    createdAt: Date(),
    name: "Wesley",
    isVerified: true,
    displayProperties: UserDisplayProperties(fontChoiceId: 0)
  )

  static let testPublicUser2 = PublicUser(
    userId: 101,
    username: "bobsmith",
    createdAt: Date(),
    name: nil,
    isVerified: false,
    displayProperties: UserDisplayProperties(fontChoiceId: 1)
  )

  static let post1 = DetailedPost(
    post: Post(
      postId: 2000,
      userId: 1,
      text:
        "check this out: Lorem ipsum dolor sit amet, consectetur adipiscing elit, sed do eiusmod tempor incididunt ut labore et dolore magna aliqua. Ut enim ad minim veniam, quis nostrud exercitation ullamco laboris nisi ut aliquip ex ea commodo consequat. Duis aute irure dolor in reprehenderit in voluptate velit esse cillum dolore eu fugiat nulla pariatur. Excepteur sint occaecat cupidatat non proident, sunt in culpa qui officia deserunt mollit anim id est laborum.",
      createdAt: Date(),
      facets: nil
    ),
    user: PublicUser(
      userId: 1,
      username: "wesleynw",
      createdAt: Date(),
      name: "Wesley 🌌",
      isVerified: true,
      displayProperties: UserDisplayProperties(fontChoiceId: 0)
    ),
    isLiked: false,
    commentCount: 0,
    images: nil,
    relevantLikes: [],
    hasOtherLikes: false,
    isPinned: false
  )

  static let comment1 = DetailedComment(
    commentId: 1,
    postId: 1,
    userId: 1,
    text: "test comment",
    createdAt: Date(),
    user: testPublicUser1,
    facets: nil,
    images: nil,
    isLiked: false
  )

  static let wrappedData = WrappedData(
    activityData: ActivityOverviewData(
      totalCount: 234,
      postCount: 10,
      commentCount: 20,
      likeCount: 100,
      imageCount: 20
    ),
    hourlyActivityData: [
      15, 7, 2, 0, 2, 7,
      15, 25, 37, 50, 63, 75,
      85, 93, 98, 100, 98, 93,
      85, 75, 63, 50, 37, 25,
    ],

    sliceData: SliceData(
      percent: 5,
      postComponent: 1.5,
      commentComponent: 2.0,
      likeComponent: 1.5
    ),
    comparativePostStatisticsData: ComparativePostStatisticsData(
      postLengthVariation: 10.16273846328,
      imageLengthVariation: -5.123
    ),
    mostLikedPost: post1,
    favoriteUsers: [
      FavoriteUserData(user: testPublicUser1, proportion: 100),
      FavoriteUserData(user: testPublicUser2, proportion: 49.554354343534),
      FavoriteUserData(user: testPublicUser1, proportion: 30.1238921738921),
      FavoriteUserData(user: testPublicUser1, proportion: 30.1238921738921),
      FavoriteUserData(user: testPublicUser1, proportion: 30.1238921738921),
    ],
    totalWordCount: 18356,
    controversialPoll: Poll(
      title: "should i add polls?",
      voteTotal: 14,
      currentUserVote: 2,
      options: [
        PollOption(title: "yes 😛", voteTotal: 8),
        PollOption(title: "i thought you’d never ask", voteTotal: 4),
        PollOption(title: "is the sky blue?", voteTotal: 2),
      ]
    ),
    generatedUtc: Date()
  )

  static let notification: Notification = Notification(
    notificationId: 0,
    userId: 0,
    postId: nil,
    commentId: nil,
    targetUserId: nil,
    targetUserUsername: nil,
    message: "new notification!",
    viewed: false,
    createdAt: Date(),
    imageBlob: nil,
    imageWidth: nil,
    imageHeight: nil,
    facets: nil,
    notificationType: "mention",
  )
}
