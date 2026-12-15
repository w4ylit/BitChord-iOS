import BitChordCore
import SwiftUI

// Ports the scaffold of MainActivity.kt: four tabs (FloatingBottomBar), each with its own page
// stack, the mini player riding above the tab bar, the queue-action toast, sheets over everything,
// and Now Playing rising from the mini player.

/// The app's tab shell.
struct RootTabView: View {
    @Environment(AppRouter.self) private var router
    @Environment(PlayerController.self) private var player
    @Environment(AppModel.self) private var model
    @Environment(AppSettings.self) private var settings
    @Environment(LikeState.self) private var likeState
    @Environment(SearchHistory.self) private var searchHistory
    @Environment(\.locale) private var locale
    @Environment(\.layoutDirection) private var layoutDirection
    @State private var downloadsReady = false

    var body: some View {
        TabView(selection: tabSelection) {
            ForEach(AppTab.allCases) { tab in
                TabStack(tab: tab)
                    .tabItem { Label(tab.title, systemImage: tab.symbol) }
                    .tag(tab)
            }
        }
        .sheet(item: Binding(get: { router.sheet }, set: { router.sheet = $0 })) { sheet in
            presented(SheetDestination(sheet: sheet))
        }
        .fullScreenCover(isPresented: router.nowPlaying.presentation) {
            // Not themed: the player is always dark, and a forced Light theme from here would
            // compete with its own `.preferredColorScheme(.dark)`.
            presented(NowPlayingScreen(), themed: false)
                // The tabs stay drawn under the player, so pulling it down shows them.
        }
        .background(GeometryReader { proxy in
            Color.clear
                .onAppear { router.nowPlaying.travel = proxy.size.height }
                .onChange(of: proxy.size.height) { height in router.nowPlaying.travel = height }
        })
        .onChange(of: player.currentSong == nil) { nothingLoaded in
            // The queue was cleared under an open player.
            if nothingLoaded { router.nowPlaying.close() }
        }
        .environment(\.downloadsReady, downloadsReady)
        // The account menu's answer for the identity requests act as (MainViewModel's
        // `loadAccount` after every identity change): the top bar's photo and the account card.
        .task(id: model.accounts.listenerKey) {
            guard model.accounts.isSignedIn, model.accounts.account == nil else { return }
            await model.accounts.refreshAccount()
        }
        .task {
            // AppModel opens the download manager a moment after launch, off the first frame; the
            // top bar's batch indicator reads it only after that.
            try? await Task.sleep(nanoseconds: 2_500_000_000)
            downloadsReady = true
        }
        #if DEBUG
        .task { openAccountDebugTarget() }
        .dockProbe()
        #endif
    }

    /// A sheet or cover hung from the TabView, given the environment this view reads. On a Mac
    /// (Catalyst) such a presentation does not inherit it, and its first view reading `AppModel`
    /// stops the app. Passed on from what is here rather than rebuilt from `AppModel`, so a host
    /// that wires its own player or settings keeps them.
    private func presented<Content: View>(_ content: Content, themed: Bool = true) -> some View {
        content
            .environment(model)
            .environment(router)
            .environment(player)
            .environment(settings)
            .environment(likeState)
            .environment(searchHistory)
            .environment(\.locale, locale)
            .environment(\.layoutDirection, layoutDirection)
            // Light and Dark force the theme on presented screens too (Theme.kt).
            .preferredColorScheme(themed ? settings.themeMode.colorScheme : nil)
    }

    #if DEBUG
    /// `-accountOpen …` (AccountDebugLaunch): the account pages open on the Home tab, stacked the
    /// way they are reached (Settings → Account & integrations → Discord).
    private func openAccountDebugTarget() {
        switch AccountDebugLaunch.target {
        case .account, .listenBrainzToken, .lastfmLogin:
            router.open(.settings)
            router.open(.account)
        case .discord, .discordToken, .discordStatus, .discordLogin:
            router.open(.settings)
            router.open(.account)
            router.open(.discord)
        case .profiles: router.present(.profileSwitcher)
        case .signIn: router.present(.googleSignIn)
        case .library: router.selectedTab = .library
        case nil: break
        }
    }
    #endif

    /// Goes through the router so re-selecting a tab pops it to its root and the Search tab
    /// focuses its field.
    private var tabSelection: Binding<AppTab> {
        Binding(
            get: { router.selectedTab },
            set: { tab in
                if tab != router.selectedTab { Haptics.shared.play(.select) }
                router.select(tab)
            }
        )
    }
}

/// One tab: its root screen in a NavigationStack over the router's path for it, with the mini
/// player and the queue notice inset above the tab bar so every page scrolls clear of them.
struct TabStack: View {
    let tab: AppTab
    @Environment(AppRouter.self) private var router

    var body: some View {
        Group {
            if #available(iOS 16.0, *) {
                NavigationStack(path: pathBinding) {
                    root
                        .appTopBar(TopBarPlacement(tab: tab, route: nil, path: router.path(for: tab)))
                        .navigationDestination(for: AppRoute.self) { route in
                            RouteDestination(route: route)
                                .appTopBar(TopBarPlacement(tab: tab, route: route, path: router.path(for: tab)))
                        }
                }
            } else {
                // iOS 15 fallback: retain a native navigation container. The route stack is
                // presented through the legacy navigation-link bridge added below.
                NavigationView {
                    LegacyRouteStack(tab: tab, routes: router.path(for: tab), root: AnyView(root))
                }
                .navigationViewStyle(StackNavigationViewStyle())
            }
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            BottomAccessory(tab: tab)
        }
    }

    private var pathBinding: Binding<[AppRoute]> {
        Binding(get: { router.path(for: tab) }, set: { router.setPath($0, for: tab) })
    }

    @ViewBuilder
    private var root: some View {
        switch tab {
        case .home: HomeScreen()
        case .explore: ExploreScreen()
        case .library: LibraryScreen()
        case .search: SearchScreen()
        }
    }
}

/// NavigationView bridge for iOS 15. It mirrors the router's path with hidden
/// NavigationLinks so pushed pages and the back button continue to use AppRouter.
private struct LegacyRouteStack: View {
    let tab: AppTab
    let routes: [AppRoute]
    let root: AnyView
    var index: Int = 0
    @Environment(AppRouter.self) private var router

    var body: some View {
        Group {
            if index == 0 {
                root
                    .appTopBar(TopBarPlacement(tab: tab, route: nil, path: routes))
            } else if routes.indices.contains(index - 1) {
                RouteDestination(route: routes[index - 1])
                    .appTopBar(TopBarPlacement(tab: tab, route: routes[index - 1], path: routes))
            } else {
                EmptyView()
            }
        }
        .background(
            NavigationLink(
                destination: LegacyRouteStack(tab: tab, routes: routes, root: root, index: index + 1),
                isActive: Binding(
                    get: { routes.count >= index + 1 },
                    set: { active in
                        if !active { router.setPath(Array(routes.prefix(index)), for: tab) }
                    }
                )
            ) { EmptyView() }
            .hidden()
        )
    }
}

/// The queue notice and the mini player, stacked above the tab bar.
private struct BottomAccessory: View {
    let tab: AppTab
    @Environment(PlayerController.self) private var player

    var body: some View {
        VStack(spacing: 8) {
            if let notice = player.notice {
                QueueNoticeView(notice: notice)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
                    .task(id: notice.id) {
                        try? await Task.sleep(nanoseconds: 2_500_000_000)
                        guard player.notice?.id == notice.id else { return }
                        withAnimation(.easeOut(duration: 0.25)) { player.notice = nil }
                    }
            }
            if player.currentSong != nil {
                MiniPlayer(tab: tab)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .padding(.bottom, player.currentSong == nil && player.notice == nil ? 0 : 8)
        .animation(.spring(response: 0.3, dampingFraction: 0.82), value: player.notice?.id)
        .animation(.spring(response: 0.3, dampingFraction: 0.82), value: player.currentSong == nil)
    }
}

/// The screen for a pushed route.
struct RouteDestination: View {
    let route: AppRoute

    var body: some View {
        switch route {
        case .album(let browseId, let seed), .playlist(let browseId, let seed):
            AlbumPlaylistScreen(browseId: browseId, seed: seed)
        case .artist(let browseId, let seed):
            ArtistScreen(browseId: browseId, seed: seed)
        case .moodGenre(let moodGenre):
            MoodGenreScreen(moodGenre: moodGenre)
        case .history:
            HistoryScreen()
        case .offlineBackup:
            OfflineBackupScreen()
        case .folder(let folder):
            DownloadsScreen(folder: folder)
        case .networkLibrary(let kind):
            NetworkLibraryScreen(kind: kind)
        case .settings:
            SettingsScreen()
        case .equalizer:
            EqualizerScreen()
        case .sources:
            SourcesScreen()
        case .account:
            AccountScreen()
        case .discord:
            DiscordScreen()
        case .listenTogether:
            ListenTogetherScreen()
        case .replay:
            ReplayScreen()
        case .libraryShowAll(let browseId, let title):
            LibraryShowAllScreen(browseId: browseId, title: title)
        }
    }
}

/// The view for a sheet.
struct SheetDestination: View {
    let sheet: AppSheet

    var body: some View {
        switch sheet {
        case .songActions(let song):
            SongActionsSheet(song: song)
                .compatibleSheetDetents(["medium", "large"])
        case .browseActions(let item):
            BrowseActionsSheet(item: item)
                .compatibleSheetDetents(["medium", "large"])
        case .playlistPicker(let songs):
            PlaylistPickerSheet(songs: songs)
                .compatibleSheetDetents(["medium", "large"])
        case .downloadManager:
            DownloadManagerSheet()
                .compatibleSheetDetents(["medium", "large"])
        case .lyricsSources:
            LyricsSourcesSheet()
        case .lyricsProvider:
            LyricsProviderSheet()
                .compatibleSheetDetents(["medium", "large"])
        case .lyricsOffset:
            LyricsOffsetSheet()
                .compatibleSheetDetents(["medium"])
        case .translationLanguage:
            TranslationLanguageSheet()
        case .profileSwitcher:
            ProfileSwitcher()
                .compatibleSheetDetents(["medium", "large"])
        case .googleSignIn:
            // Android covers the whole app; a full-height sheet is the iOS form of an in-app
            // sign-in page, and swiping it down is the back gesture that closed Android's.
            GoogleSignInScreen()
                .compatibleSheetDetents(["large"])
        case .partyInvite:
            NavigationView { ListenTogetherScreen() }
        }
    }
}


private extension View {
    @ViewBuilder
    func compatibleSheetDetents(_ detents: [String]) -> some View {
        if #available(iOS 16.0, *) {
            let values = Set(detents.map { $0 == "medium" ? PresentationDetent.medium : PresentationDetent.large })
            self.presentationDetents(values)
        } else {
            self
        }
    }
}
