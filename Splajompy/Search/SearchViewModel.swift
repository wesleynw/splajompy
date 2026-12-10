import Foundation

enum SearchState {
  case idle
  case loading
  case error(Error)
  case loaded([PublicUserDTO])
}

extension SearchView {
  @MainActor @Observable class ViewModel {
    var state: SearchState = .idle

    private let profileService: UserStoreProtocol

    init(profileService: UserStoreProtocol = UserStore()) {
      self.profileService = profileService
    }

    func searchUsers(prefix: String) async {
      guard !prefix.isEmpty else {
        clearResults()
        return
      }

      state = .loading

      let result = await profileService.getUserFromUsernamePrefix(
        prefix: prefix
      )

      switch result {
      case .success(let users):
        state = .loaded(users)
      case .failure(let error):
        state = .error(error)

      }
    }

    func clearResults() {
      state = .idle
    }
  }
}
