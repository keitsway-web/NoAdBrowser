import SwiftUI
import WebKit

struct FavoriteSite: Identifiable {
    let id = UUID()
    let name: String
    let url: String
    let iconName: String
    let color: Color
}

public struct MainBrowserView: View {
    @State private var tabs: [WebTab] = [WebTab(title: "Google", url: URL(string: "https://www.google.com"))]
    @State private var activeTabIndex: Int = 0
    @State private var urlInputText: String = "https://www.google.com"
    @State private var isAddressBarFocused: Bool = false

    @State private var isAdBlockEnabled: Bool = true
    @State private var blockedCount: Int = 0
    @State private var canGoBack: Bool = false
    @State private var canGoForward: Bool = false

    // Video downloader manager reference
    @ObservedObject var downloader = VideoDownloader.shared
    @State private var isShowFloatingProgressMeter: Bool = true
    @State private var playingLocalVideoURL: URL? = nil
    @State private var playingLocalVideoTitle: String = ""

    // Video detection & Download states
    @State private var detectedVideos: [DetectedVideo] = []
    @State private var selectedVideoForDownload: DetectedVideo? = nil
    @State private var isShowingDownloadManager: Bool = false
    @State private var isShowingTabManager: Bool = false

    // Web Archive & History Sheet states
    @State private var webArchives: [WebArchiveItem] = []
    @State private var browsingHistory: [BrowsingHistoryItem] = []
    @State private var cacheClearMode: CacheClearMode = .manual
    @State private var isShowingWebArchiveFolder: Bool = false
    @State private var isShowingHistoryAndSettings: Bool = false

    // History Jump Sheet states
    @State private var activeWKWebView: WKWebView? = nil
    @State private var historyListToShow: [WKBackForwardListItem]? = nil
    @State private var historyTitle: String = ""

    // Favorite Sites List
    @State private var favoriteSites: [FavoriteSite] = [
        FavoriteSite(name: "Google", url: "https://www.google.com", iconName: "magnifyingglass.circle.fill", color: .blue),
        FavoriteSite(name: "YouTube", url: "https://www.youtube.com", iconName: "play.rectangle.fill", color: .red),
        FavoriteSite(name: "Yahoo", url: "https://www.yahoo.co.jp", iconName: "y.circle.fill", color: .purple),
        FavoriteSite(name: "Twitter (X)", url: "https://x.com", iconName: "bubble.left.and.bubble.right.fill", color: .blue),
        FavoriteSite(name: "Wikipedia", url: "https://ja.wikipedia.org", iconName: "book.fill", color: .gray),
        FavoriteSite(name: "Amazon", url: "https://www.amazon.co.jp", iconName: "cart.fill", color: .orange)
    ]


    public var body: some View {
        VStack(spacing: 0) {
            // Top Navigation Bar & Address Field (with Top Reload Button)
            topNavigationBar

            // Favorite Sites Overlay Grid
            if isAddressBarFocused {
                favoritesOverlayGrid
            }

            // Main Web View
            if !tabs.isEmpty && activeTabIndex < tabs.count {
                BrowserWebView(
                    url: $tabs[activeTabIndex].url,
                    title: $tabs[activeTabIndex].title,
                    isLoading: $tabs[activeTabIndex].isLoading,
                    canGoBack: $canGoBack,
                    canGoForward: $canGoForward,
                    blockedCount: $blockedCount,
                    isAdBlockEnabled: isAdBlockEnabled,
                    onVideoDetected: { video in
                        if !detectedVideos.contains(where: { $0.originalURL == video.originalURL }) {
                            detectedVideos.append(video)
                        }
                    },
                    onWebViewCreated: { webView in
                        self.activeWKWebView = webView
                    }
                )
            } else {
                Spacer()
            }

            // Floating Download Progress Meter Bar
            if downloader.remainingCount > 0 && isShowFloatingProgressMeter {
                downloadProgressFloatingBar
            }

            // Bottom Navigation Toolbar
            bottomToolbar
        }
        .preferredColorScheme(.dark)
        .sheet(item: $selectedVideoForDownload) { video in
            VideoDownloadModalView(detectedVideo: video) { resolution in
                VideoDownloader.shared.startDownload(video: video, resolution: resolution)
                isShowingDownloadManager = true
            }
        }
        .sheet(isPresented: $isShowingDownloadManager) {
            DownloadManagerView()
        }
        .sheet(isPresented: $isShowingTabManager) {
            TabManagerModalView(tabs: $tabs, activeIndex: $activeTabIndex)
        }
        .sheet(isPresented: $isShowingWebArchiveFolder) {
            WebArchiveFolderView(archives: $webArchives, onOpenURL: { url in
                tabs[activeTabIndex].url = url
            })
        }
        .sheet(isPresented: $isShowingHistoryAndSettings) {
            BrowsingHistoryView(historyItems: $browsingHistory, cacheClearMode: $cacheClearMode, onOpenURL: { url in
                tabs[activeTabIndex].url = url
            })
        }
        .sheet(item: $historyListToShow) { historyItems in
            HistoryJumpSheet(title: historyTitle, items: historyItems) { item in
                activeWKWebView?.go(to: item)
            }
        }
        .fullScreenCover(item: $playingLocalVideoURL) { url in
            CustomVideoPlayerView(videoURL: url, title: playingLocalVideoTitle)
        }
        .onChange(of: tabs[activeTabIndex].url) { newURL in
            if let newURL = newURL {
                urlInputText = newURL.absoluteString
                // Add to browsing history
                let history = BrowsingHistoryItem(title: tabs[activeTabIndex].title, urlString: newURL.absoluteString)
                browsingHistory.insert(history, at: 0)
            }
        }
    }

    // MARK: - Floating Download Progress Meter Bar
    private var downloadProgressFloatingBar: some View {
        HStack(spacing: 12) {
            Image(systemName: "arrow.down.circle.fill")
                .font(.title3)
                .foregroundColor(.blue)

            VStack(alignment: .leading, spacing: 2) {
                HStack {
                    Text("ダウンロード中: あと \(downloader.remainingCount) ファイル")
                        .font(Font.caption.weight(.bold))
                        .foregroundColor(.primary)

                    Spacer()

                    Text("\(Int(downloader.activeProgress * 100))%")
                        .font(Font.caption2.weight(.bold))
                        .foregroundColor(.blue)
                }

                ProgressView(value: downloader.activeProgress)
                    .progressViewStyle(LinearProgressViewStyle(tint: .blue))
            }

            Button(action: {
                isShowingDownloadManager = true
            }) {
                Text("詳細")
                    .font(Font.caption2.weight(.bold))
                    .foregroundColor(.white)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(Color.blue)
                    .cornerRadius(6)
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 8)
        .background(Color(UIColor.tertiarySystemGroupedBackground))
        .border(Color(UIColor.separator), width: 0.5)
        .transition(.move(edge: .bottom).combined(with: .opacity))
    }

    // MARK: - Top Address Bar UI (with Top Reload Button & Translate)
    private var topNavigationBar: some View {
        HStack(spacing: 8) {
            Button(action: {
                isAdBlockEnabled.toggle()
            }) {
                HStack(spacing: 4) {
                    Image(systemName: isAdBlockEnabled ? "shield.checkmark.fill" : "shield.slash.fill")
                        .foregroundColor(isAdBlockEnabled ? .green : .red)

                    Text(isAdBlockEnabled ? "保護中 (\(blockedCount))" : "保護OFF")
                        .font(Font.caption2.weight(.bold))
                        .foregroundColor(isAdBlockEnabled ? .green : .red)
                }
                .padding(.horizontal, 8)
                .padding(.vertical, 6)
                .background(isAdBlockEnabled ? Color.green.opacity(0.15) : Color.red.opacity(0.15))
                .cornerRadius(8)
            }

            HStack {
                Image(systemName: "magnifyingglass")
                    .foregroundColor(.gray)

                TextField("URLまたはキーワードを入力", text: $urlInputText, onEditingChanged: { isEditing in
                    withAnimation {
                        self.isAddressBarFocused = isEditing
                    }
                }, onCommit: {
                    loadURLFromInput()
                    isAddressBarFocused = false
                })
                .keyboardType(.URL)
                .autocapitalization(.none)
                .disableAutocorrection(true)

                // Top Reload Button
                Button(action: {
                    activeWKWebView?.reload()
                }) {
                    Image(systemName: "arrow.clockwise")
                        .foregroundColor(.blue)
                        .font(.subheadline)
                }

                if tabs[activeTabIndex].isLoading {
                    ProgressView()
                        .scaleEffect(0.7)
                }
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 8)
            .background(Color(UIColor.tertiarySystemFill))
            .cornerRadius(10)
        }
        .padding(.horizontal)
        .padding(.vertical, 6)
        .background(Color(UIColor.secondarySystemBackground))
    }

    // MARK: - Favorites Grid UI
    private var favoritesOverlayGrid: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("⭐ お気に入りショートカット")
                    .font(Font.caption.weight(.bold))
                    .foregroundColor(.secondary)

                Spacer()

                Button("閉じる") {
                    withAnimation { isAddressBarFocused = false }
                }
                .font(.caption)
                .foregroundColor(.blue)
            }

            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 12), count: 3), spacing: 12) {
                ForEach(favoriteSites) { site in
                    Button(action: {
                        urlInputText = site.url
                        loadURLFromInput()
                        withAnimation { isAddressBarFocused = false }
                    }) {
                        HStack(spacing: 8) {
                            Image(systemName: site.iconName)
                                .font(.title3)
                                .foregroundColor(site.color)
                            Text(site.name)
                                .font(Font.caption.weight(.bold))
                                .foregroundColor(.primary)
                                .lineLimit(1)
                        }
                        .padding(.vertical, 10)
                        .padding(.horizontal, 8)
                        .frame(maxWidth: .infinity)
                        .background(Color(UIColor.secondarySystemGroupedBackground))
                        .cornerRadius(10)
                    }
                }
            }
        }
        .padding()
        .background(Color(UIColor.systemGroupedBackground))
        .transition(.move(edge: .top).combined(with: .opacity))
    }

    // MARK: - Bottom Navigation Toolbar
    private var bottomToolbar: some View {
        HStack {
            Button(action: {
                activeWKWebView?.goBack()
            }) {
                Image(systemName: "chevron.left")
                    .font(.title3)
            }
            .disabled(!canGoBack)
            .contextMenu {
                Button(action: {
                    if let backList = activeWKWebView?.backForwardList.backList, !backList.isEmpty {
                        self.historyTitle = "戻る履歴（どこまで戻るか選択）"
                        self.historyListToShow = backList.reversed()
                    }
                }) {
                    Label("戻る履歴の一覧を表示", systemImage: "clock.arrow.circlepath")
                }
            }

            Spacer()

            Button(action: {
                activeWKWebView?.goForward()
            }) {
                Image(systemName: "chevron.right")
                    .font(.title3)
            }
            .disabled(!canGoForward)
            .contextMenu {
                Button(action: {
                    if let forwardList = activeWKWebView?.backForwardList.forwardList, !forwardList.isEmpty {
                        self.historyTitle = "進む履歴"
                        self.historyListToShow = forwardList
                    }
                }) {
                    Label("進む履歴の一覧を表示", systemImage: "clock.arrow.circlepath")
                }
            }

            Spacer()

            // Video Stream Sniffer Button
            Button(action: {
                if let lastVideo = detectedVideos.last {
                    selectedVideoForDownload = lastVideo
                }
            }) {
                ZStack(alignment: .topTrailing) {
                    Image(systemName: "arrow.down.circle")
                        .font(.title2)
                        .foregroundColor(detectedVideos.isEmpty ? .gray : .blue)

                    if !detectedVideos.isEmpty {
                        Text("\(detectedVideos.count)")
                            .font(Font.caption2.weight(.bold))
                            .foregroundColor(.white)
                            .padding(4)
                            .background(Color.red)
                            .clipShape(Circle())
                            .offset(x: 10, y: -8)
                    }
                }
            }
            .disabled(detectedVideos.isEmpty)

            Spacer()

            // Download Manager Button
            Button(action: { isShowingDownloadManager = true }) {
                ZStack(alignment: .topTrailing) {
                    Image(systemName: "folder")
                        .font(.title3)

                    if downloader.remainingCount > 0 {
                        Text("\(downloader.remainingCount)")
                            .font(Font.caption2.weight(.bold))
                            .foregroundColor(.white)
                            .padding(3)
                            .background(Color.blue)
                            .clipShape(Circle())
                            .offset(x: 8, y: -6)
                    }
                }
            }

            Spacer()

            Button(action: { isShowingTabManager = true }) {
                ZStack {
                    Image(systemName: "square.on.square")
                        .font(.title3)
                    Text("\(tabs.count)")
                        .font(Font.caption2.weight(.bold))
                }
            }

            Spacer()

            // Settings & Tools Menu (Translate, Web Archive, History, Clear Cache)
            Menu {
                Button(action: {
                    isShowingHistoryAndSettings = true
                }) {
                    Label("閲覧履歴 ＆ キャッシュ設定", systemImage: "clock")
                }

                Button(action: {
                    isShowingWebArchiveFolder = true
                }) {
                    Label("サイトの魚拓フォルダ", systemImage: "camera.on.rectangle")
                }

                Button(action: {
                    saveCurrentPageAsFishprintArchive()
                }) {
                    Label("このページを魚拓として保存", systemImage: "square.and.arrow.down")
                }

                Button(action: {
                    translateCurrentPageToJapanese()
                }) {
                    Label("ページを日本語に翻訳", systemImage: "character.book.closed")
                }

                Button(action: {
                    if let currentURL = tabs[activeTabIndex].url?.absoluteString {
                        let newSite = FavoriteSite(
                            name: tabs[activeTabIndex].title,
                            url: currentURL,
                            iconName: "star.fill",
                            color: .yellow
                        )
                        favoriteSites.append(newSite)
                    }
                }) {
                    Label("このページをお気に入りに追加", systemImage: "star")
                }

                Button(action: {
                    let incognitoTab = WebTab(title: "シークレット", url: URL(string: "https://www.google.com"))
                    tabs.append(incognitoTab)
                    activeTabIndex = tabs.count - 1
                }) {
                    Label("新しいシークレットタブ", systemImage: "hand.raised.fill")
                }
            } label: {
                Image(systemName: "ellipsis.circle")
                    .font(.title3)
            }
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 10)
        .background(Color(UIColor.secondarySystemBackground))
    }

    private func saveCurrentPageAsFishprintArchive() {
        guard let currentURL = tabs[activeTabIndex].url?.absoluteString else { return }
        let newArchive = WebArchiveItem(
            title: tabs[activeTabIndex].title,
            urlString: currentURL,
            savedDate: Date(),
            imageFileName: "snapshot_\(Int(Date().timeIntervalSince1970)).png"
        )
        webArchives.insert(newArchive, at: 0)
    }

    private func translateCurrentPageToJapanese() {
        guard let currentURLString = tabs[activeTabIndex].url?.absoluteString,
              let encoded = currentURLString.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) else { return }
        let translateURLString = "https://translate.google.com/translate?sl=auto&tl=ja&u=\(encoded)"
        if let targetURL = URL(string: translateURLString) {
            tabs[activeTabIndex].url = targetURL
        }
    }

    private func loadURLFromInput() {
        var text = urlInputText.trimmingCharacters(in: .whitespacesAndNewlines)
        if text.isEmpty { return }

        let lower = text.lowercased()

        let knownShortcutMap: [String: String] = [
            "youtube": "https://www.youtube.com",
            "yahoo": "https://www.yahoo.co.jp",
            "google": "https://www.google.com",
            "twitter": "https://x.com",
            "x": "https://x.com",
            "amazon": "https://www.amazon.co.jp",
            "wikipedia": "https://ja.wikipedia.org",
            "instagram": "https://www.instagram.com"
        ]

        if let shortcutURL = knownShortcutMap[lower] {
            text = shortcutURL
        } else if !text.hasPrefix("http://") && !text.hasPrefix("https://") {
            if text.contains(".") && !text.contains(" ") {
                text = "https://" + text
            } else if text.contains("www.") {
                text = "https://" + text
            } else {
                let encoded = text.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? text
                text = "https://www.google.com/search?q=\(encoded)"
            }
        }

        if let validURL = URL(string: text) {
            detectedVideos.removeAll()
            tabs[activeTabIndex].url = validURL
        }
    }
}

// MARK: - History Jump Sheet Component (iOS 14.3 Compatible)
extension WKBackForwardListItem: Identifiable {
    public var id: String { self.url.absoluteString }
}

extension Array: Identifiable where Element == WKBackForwardListItem {
    public var id: String { self.first?.url.absoluteString ?? UUID().uuidString }
}

struct HistoryJumpSheet: View {
    let title: String
    let items: [WKBackForwardListItem]
    let onSelect: (WKBackForwardListItem) -> Void
    @Environment(\.presentationMode) var presentationMode

    var body: some View {
        NavigationView {
            List(items) { item in
                Button(action: {
                    onSelect(item)
                    presentationMode.wrappedValue.dismiss()
                }) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(item.title ?? "Web Page")
                            .font(Font.body.weight(.bold))
                            .foregroundColor(.primary)
                            .lineLimit(1)
                        Text(item.url.absoluteString)
                            .font(.caption)
                            .foregroundColor(.secondary)
                            .lineLimit(1)
                    }
                    .padding(.vertical, 4)
                }
            }
            .navigationTitle(title)
            .navigationBarItems(trailing: Button("閉じる") {
                presentationMode.wrappedValue.dismiss()
            })
        }
    }
}

// MARK: - Tab Manager Modal
struct TabManagerModalView: View {
    @Binding var tabs: [WebTab]
    @Binding var activeIndex: Int
    @Environment(\.presentationMode) var presentationMode

    var body: some View {
        NavigationView {
            List {
                ForEach(0..<tabs.count, id: \.self) { index in
                    HStack {
                        VStack(alignment: .leading) {
                            Text(tabs[index].title)
                                .font(Font.headline.weight(.bold))
                            Text(tabs[index].url?.absoluteString ?? "")
                                .font(.caption)
                                .foregroundColor(.secondary)
                                .lineLimit(1)
                        }
                        Spacer()
                        if index == activeIndex {
                            Image(systemName: "checkmark.circle.fill")
                                .foregroundColor(.blue)
                        }
                    }
                    .contentShape(Rectangle())
                    .onTapGesture {
                        activeIndex = index
                        presentationMode.wrappedValue.dismiss()
                    }
                }
                .onDelete { offsets in
                    tabs.remove(atOffsets: offsets)
                    if tabs.isEmpty {
                        tabs.append(WebTab())
                        activeIndex = 0
                    } else if activeIndex >= tabs.count {
                        activeIndex = tabs.count - 1
                    }
                }
            }
            .navigationTitle("タブ管理")
            .navigationBarItems(
                leading: Button(action: {
                    tabs.append(WebTab())
                    activeIndex = tabs.count - 1
                    presentationMode.wrappedValue.dismiss()
                }) {
                    Label("新しいタブ", systemImage: "plus")
                },
                trailing: Button("完了") {
                    presentationMode.wrappedValue.dismiss()
                }
            )
        }
    }
}

