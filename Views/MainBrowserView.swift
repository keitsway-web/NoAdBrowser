import SwiftUI

public struct MainBrowserView: View {
    @State private var tabs: [WebTab] = [WebTab(title: "Google", url: URL(string: "https://www.google.com"))]
    @State private var activeTabIndex: Int = 0
    @State private var urlInputText: String = "https://www.google.com"

    @State private var isAdBlockEnabled: Bool = true
    @State private var canGoBack: Bool = false
    @State private var canGoForward: Bool = false

    // Video detection & Download state
    @State private var detectedVideos: [DetectedVideo] = []
    @State private var selectedVideoForDownload: DetectedVideo? = nil
    @State private var isShowingDownloadManager: Bool = false
    @State private var isShowingTabManager: Bool = false

    public var body: some View {
        VStack(spacing: 0) {
            // Top Navigation Bar / Address Bar
            topNavigationBar

            // Main Web View
            if !tabs.isEmpty && activeTabIndex < tabs.count {
                BrowserWebView(
                    url: $tabs[activeTabIndex].url,
                    title: $tabs[activeTabIndex].title,
                    isLoading: $tabs[activeTabIndex].isLoading,
                    canGoBack: $canGoBack,
                    canGoForward: $canGoForward,
                    isAdBlockEnabled: isAdBlockEnabled,
                    onVideoDetected: { video in
                        if !detectedVideos.contains(where: { $0.originalURL == video.originalURL }) {
                            detectedVideos.append(video)
                        }
                    }
                )
            } else {
                Spacer()
            }

            // Bottom Control Toolbar
            bottomToolbar
        }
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
        .onChange(of: tabs[activeTabIndex].url) { newURL in
            if let newURL = newURL {
                urlInputText = newURL.absoluteString
            }
        }
    }

    // MARK: - Top Address Bar UI
    private var topNavigationBar: some View {
        HStack(spacing: 8) {
            // AdBlock Status Toggle Button
            Button(action: {
                isAdBlockEnabled.toggle()
            }) {
                HStack(spacing: 4) {
                    Image(systemName: isAdBlockEnabled ? "shield.fill" : "shield.slash")
                        .foregroundColor(isAdBlockEnabled ? .green : .red)
                    if isAdBlockEnabled {
                        Text("ON")
                            .font(.caption2)
                            .bold()
                            .foregroundColor(.green)
                    }
                }
                .padding(6)
                .background(isAdBlockEnabled ? Color.green.opacity(0.15) : Color.red.opacity(0.15))
                .cornerRadius(8)
            }

            // URL Address Text Field
            HStack {
                Image(systemName: "magnifyingglass")
                    .foregroundColor(.gray)

                TextField("URLまたは検索ワードを入力", text: $urlInputText, onCommit: {
                    loadURLFromInput()
                })
                .keyboardType(.URL)
                .autocapitalization(.none)
                .disableAutocorrection(true)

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

    // MARK: - Bottom Control Toolbar UI
    private var bottomToolbar: some View {
        HStack {
            // Back
            Button(action: { /* Handled in WebView via gestures/commands */ }) {
                Image(systemName: "chevron.left")
                    .font(.title3)
            }
            .disabled(!canGoBack)

            Spacer()

            // Forward
            Button(action: { /* Handled in WebView */ }) {
                Image(systemName: "chevron.right")
                    .font(.title3)
            }
            .disabled(!canGoForward)

            Spacer()

            // Detected Video Download Button (with badge)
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
                            .font(.caption2)
                            .bold()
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
                Image(systemName: "folder")
                    .font(.title3)
            }

            Spacer()

            // Tabs Manager Button
            Button(action: { isShowingTabManager = true }) {
                ZStack {
                    Image(systemName: "square.on.square")
                        .font(.title3)
                    Text("\(tabs.count)")
                        .font(.caption2)
                        .bold()
                }
            }
        }
        .padding(.horizontal, 24)
        .padding(.vertical, 10)
        .background(Color(UIColor.secondarySystemBackground))
    }

    private func loadURLFromInput() {
        var text = urlInputText.trimmingCharacters(in: .whitespacesAndNewlines)
        if text.isEmpty { return }

        if !text.hasPrefix("http://") && !text.hasPrefix("https://") {
            if text.contains(".") && !text.contains(" ") {
                text = "https://" + text
            } else {
                let encoded = text.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? text
                text = "https://www.google.com/search?q=\(encoded)"
            }
        }

        if let validURL = URL(string: text) {
            detectedVideos.removeAll() // Reset video detections for new page
            tabs[activeTabIndex].url = validURL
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
                                .font(.headline)
                            Text(tabs[index].url?.absoluteString ?? "")
                                .font(.caption)
                                .foregroundColor(.secondary)
                                .lineLimit(1)
                        }
                        Spacer()
                        if index == activeIndex {
                            Image(systemName: "checkmark")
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
