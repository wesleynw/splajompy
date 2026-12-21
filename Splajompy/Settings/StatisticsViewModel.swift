import SwiftUI

enum StatisticsState {
  case idle
  case loading
  case loaded(AppStatistics)
  case failed(Error)
}

extension StatisticsView {
  @MainActor @Observable class ViewModel {
    var state: StatisticsState = .idle
    let profileService: UserStoreProtocol

    init(profileService: UserStoreProtocol = UserStore()) {
      self.profileService = profileService
    }

    func load(showLoadingState: Bool = false) async {
      if showLoadingState {
        state = .loading
      }

      let result = await profileService.getAppStatistics()

      switch result {
      case .success(let stats):
        state = .loaded(stats)
      case .failure(let error):
        state = .failed(error)
      }
    }
  }
}
