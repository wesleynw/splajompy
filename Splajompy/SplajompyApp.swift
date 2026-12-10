import PostHog
import SwiftData
import SwiftUI

@main
struct SplajompyApp: App {
  #if os(iOS)
    @UIApplicationDelegateAdaptor private var appDelegate: AppDelegate
  #else
    @NSApplicationDelegateAdaptor private var appDelegate: AppDelegate
  #endif

  @State private var routingHelper = RoutingHelper.shared
  @State private var selection: Int = 0

  @State private var tab0Path = NavigationPath()
  @State private var tab1Path = NavigationPath()
  @State private var tab2Path = NavigationPath()
  @State private var tab3Path = NavigationPath()

  @State private var authManager: AuthManager = AuthManager.shared
  @State private var notificationBadgeStore = NotificationBadgeStore.shared
  @Environment(\.scenePhase) private var scenePhase
  @AppStorage("appearance_mode") var appearanceMode: String = "Automatic"
  @AppStorage("notification_badge_enabled") private
    var isNotificationBadgeEnabled: Bool = false

  init() {
    initializeOtel()
    initializePostHog()
    initializeImageCache()
  }

  var body: some Scene {
    #if os(iOS)
      WindowGroup {
        mainContent
          .modelContainer(for: [User.self])
          .modelContainer(
            for: [
              OrderedPostList.self, Post.self, PublicUser.self, Facet.self, Poll.self,
              PollOption.self, ImageModel.self, RelevantLike.self,
            ], inMemory: true)
      }
    #else
      Window("Splajompy", id: "main") {
        mainContent
          .toolbar(removing: .title)
          .modelContainer(for: [User.self])
          .modelContainer(
            for: [
              OrderedPostList.self, Post.self, PublicUser.self, Facet.self, Poll.self,
              PollOption.self, ImageModel.self, RelevantLike.self,
            ], inMemory: true)
      }
      .commands {
        CommandMenu("Feed") {
          Button {
            NotificationCenter.default.post(
              name: .userRefreshingFeed,
              object: nil
            )
          } label: {
            Label("Refresh", systemImage: "arrow.clockwise")
              .labelStyle(.titleAndIcon)
          }
          .keyboardShortcut("r")
        }
      }
      .defaultSize(width: 1250, height: 800)
      .windowResizability(.contentMinSize)
    #endif

    #if os(macOS)
      Settings {
        Group {
          switch authManager.authState {
          case .unknown:
            ProgressView()
              .controlSize(.small)
          case .authenticated:
            MacSettingsView()
          case .unauthenticated:
            SignedOutSettingsView()
          }
        }
        .postHogScreenView()
        .preferredColorScheme(colorScheme)
        .environment(authManager)
      }
    #endif
  }

  @ViewBuilder
  private var mainContent: some View {
    Group {
      switch authManager.authState {
      case .unknown:
        ProgressView()
          #if os(macOS)
            .controlSize(.small)
            .toolbar(removing: .title)
            .toolbarBackgroundVisibility(.hidden, for: .windowToolbar)
          #endif
      case .authenticated:
        authenticatedView
          .onOpenURL { url in
            handleDeepLink(url)
          }
          #if os(iOS)
            .modifier(OnboardingSheetViewModifier())
          #endif
          .modify {
            if #available(iOS 18, *) {
              $0.tabViewStyle(.sidebarAdaptable)
            }
          }
          .environment(notificationBadgeStore)
      case .unauthenticated:
        SplashScreenView()
          .postHogScreenView()
          #if os(macOS)
            .toolbar(removing: .title)
            .toolbarBackgroundVisibility(.hidden, for: .windowToolbar)
          #endif
      }
    }
    .modifier(SwiftDataFlusher())
    .modifier(
      NavigateOnNotificationModifier(
        pendingRoute: $routingHelper.pendingRoute,
        onRoute: handleRoute
      )
    )
    .onReceive(NotificationCenter.default.publisher(for: .userDidSignOut)) {
      _ in
      handleUserSignOut()
    }
    .modifier(SupportedVersionViewModifier())
    .environment(authManager)
    .preferredColorScheme(colorScheme)
    .task(id: authManager.authState) {
      guard isNotificationBadgeEnabled,
        case .authenticated = authManager.authState
      else { return }
      await notificationBadgeStore.refresh()
    }
    .onChange(of: isNotificationBadgeEnabled) { _, isEnabled in
      guard isEnabled, case .authenticated = authManager.authState else {
        return
      }
      Task { await notificationBadgeStore.refresh() }
    }
    .onChange(of: scenePhase) { _, newPhase in
      guard isNotificationBadgeEnabled, newPhase == .active,
        case .authenticated = authManager.authState
      else { return }
      Task { await notificationBadgeStore.refresh() }
    }
  }

  @available(iOS 18, *)
  @ViewBuilder
  private var modernTabView: some View {
    TabView(selection: $selection) {
      Tab("Home", systemImage: "house", value: 0) {
        NavigationStack(path: $tab0Path) {
          FeedView()
            .postHogScreenView()
            .navigationDestination(for: Route.self) { route in
              routeDestination(route)
            }
        }
      }

      Tab("Notifications", systemImage: "bell", value: 1) {
        NavigationStack(path: $tab1Path) {
          NotificationsView()
            .postHogScreenView()
            .navigationDestination(for: Route.self) { route in
              routeDestination(route)
            }
        }
      }
      .badge(
        isNotificationBadgeEnabled ? notificationBadgeStore.unreadCount : 0
      )

      Tab("Search", systemImage: "magnifyingglass", value: 2) {
        NavigationStack(path: $tab2Path) {
          SearchView()
            .postHogScreenView()
            .navigationDestination(for: Route.self) { route in
              routeDestination(route)
            }
        }
      }

      Tab("Profile", systemImage: "person.circle", value: 3) {
        NavigationStack(path: $tab3Path) {
          CurrentUserView()
            .postHogScreenView()
            .navigationDestination(for: Route.self) { route in
              routeDestination(route)
            }
            .navigationDestination(for: SettingsRoute.self) { route in
              settingsRouteDestination(route)
            }
        }
      }
    }
  }

  @ViewBuilder
  private var legacyTabView: some View {
    TabView(selection: $selection) {
      NavigationStack(path: $tab0Path) {
        FeedView()
          .postHogScreenView()
          .navigationDestination(for: Route.self) { route in
            routeDestination(route)
          }
      }
      .tabItem {
        Label("Home", systemImage: "house")
      }
      .tag(0)

      NavigationStack(path: $tab1Path) {
        NotificationsView()
          .postHogScreenView()
          .navigationDestination(for: Route.self) { route in
            routeDestination(route)
          }
      }
      .tabItem {
        Label("Notifications", systemImage: "bell")
      }
      .tag(1)
      .badge(
        isNotificationBadgeEnabled ? notificationBadgeStore.unreadCount : 0
      )

      NavigationStack(path: $tab2Path) {
        SearchView()
          .postHogScreenView()
          .navigationDestination(for: Route.self) { route in
            routeDestination(route)
          }
      }
      .tabItem {
        Label("Search", systemImage: "magnifyingglass")
      }
      .tag(2)

      NavigationStack(path: $tab3Path) {
        CurrentUserView()
          .postHogScreenView()
          .navigationDestination(for: Route.self) { route in
            routeDestination(route)
          }
          .navigationDestination(for: SettingsRoute.self) { route in
            settingsRouteDestination(route)
          }
      }
      .tabItem {
        Label("Profile", systemImage: "person.circle")
      }
      .tag(3)
    }
  }

  @ViewBuilder
  private var authenticatedView: some View {
    if #available(iOS 18, *) {
      modernTabView
    } else {
      legacyTabView
    }
  }

  private var colorScheme: ColorScheme? {
    switch appearanceMode {
    case "Light":
      return .light
    case "Dark":
      return .dark
    default:
      return nil
    }
  }

  @ViewBuilder
  private func routeDestination(_ route: Route) -> some View {
    switch route {
    case .profile(let id, let username):
      if let userId = Int(id) {
        UserView(
          userId: userId,
          username: username
        )
        .postHogScreenView()
      } else {
        EmptyView()
      }
    case .post(let id):
      StandalonePostView(postId: id)
        .postHogScreenView()
    case .followingList(let userId):
      UserListView(identifier: userId, userListVariant: .following)
        .postHogScreenView()
    case .mutualsList(let userId):
      UserListView(identifier: userId, userListVariant: .mutuals)
        .postHogScreenView()
    case .notificationActorsList(let notificationId, let postId):
      UserListView(
        identifier: notificationId,
        userListVariant: .notification,
        postId: postId
      )
      .postHogScreenView()
    }
  }

  @ViewBuilder
  private func settingsRouteDestination(_ route: SettingsRoute) -> some View {
    switch route {
    case .settings:
      SettingsView()
        .postHogScreenView()
    case .account:
      AccountSettingsView()
        .postHogScreenView()
    case .appearance:
      AppearanceSwitcher()
        .postHogScreenView()
    case .appIcon:
      #if os(iOS)
        AppIconPickerView()
          .postHogScreenView()
      #else
        EmptyView()
      #endif
    case .support:
      RequestSupportView()
        .postHogScreenView()
    case .about:
      AboutView()
        .postHogScreenView()
    case .notifications:
      PushNotificationSettingsView()
        .postHogScreenView()
    case .statistics:
      StatisticsView()
        .postHogScreenView()
    case .debug:
      DebugView()
        .postHogScreenView()
    }
  }

  private func handleDeepLink(_ url: URL) {
    if let route = parseDeepLink(url) {
      handleRoute(to: route)
    }
  }

  private func handleRoute(to route: Route) {
    switch selection {
    case 0:
      tab0Path.append(route)
    case 1:
      tab1Path.append(route)
    case 2:
      tab2Path.append(route)
    case 3:
      tab3Path.append(route)
    default:  // huh
      tab0Path.append(route)
    }
  }

  private func handleUserSignOut() {
    tab0Path = NavigationPath()
    tab1Path = NavigationPath()
    tab2Path = NavigationPath()
    tab3Path = NavigationPath()

    selection = 0
    notificationBadgeStore.clear()
    PostHogSDK.shared.reset()
  }
}
