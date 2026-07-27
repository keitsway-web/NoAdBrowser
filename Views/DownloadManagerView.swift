import SwiftUI
import AVKit

public struct DownloadManagerView: View {
    @ObservedObject var downloader = VideoDownloader.shared
    @Environment(\.presentationMode) var presentationMode
    @State private var activeShareURL: URL? = nil
    @State private var playingVideoURL: URL? = nil

    public var body: some View {
        NavigationView {
            Group {
                if downloader.downloads.isEmpty {
                    VStack(spacing: 16) {
                        Image(systemName: "arrow.down.square")
                            .font(.system(size: 64))
                            .foregroundColor(.gray)
                        Text("ダウンロード履歴はありません")
                            .font(.headline)
                            .foregroundColor(.secondary)
                    }
                } else {
                    List {
                        ForEach(downloader.downloads) { item in
                            DownloadRow(item: item, onShare: { url in
                                self.activeShareURL = url
                            }, onPlay: { url in
                                self.playingVideoURL = url
                            })
                        }
                    }
                    .listStyle(InsetGroupedListStyle())
                }
            }
            .navigationTitle("ダウンロード")
            .navigationBarItems(trailing: Button("完了") {
                presentationMode.wrappedValue.dismiss()
            })
            .sheet(item: $activeShareURL) { url in
                ActivityViewController(activityItems: [url])
            }
            .fullScreenCover(item: $playingVideoURL) { url in
                VideoPlayerView(url: url)
            }
        }
    }
}

// MARK: - Single Download Row Component
struct DownloadRow: View {
    let item: DownloadItem
    let onShare: (URL) -> Void
    let onPlay: (URL) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text(item.title)
                        .font(.body)
                        .bold()
                        .lineLimit(1)

                    Text("解像度: \(item.resolutionName)")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
                Spacer()

                statusBadge
            }

            switch item.status {
            case .downloading(let progress):
                ProgressView(value: progress)
                    .progressViewStyle(LinearProgressViewStyle(tint: .blue))

            case .combining:
                HStack {
                    ProgressView()
                        .scaleEffect(0.8)
                    Text("動画を結合・変換中...")
                        .font(.caption)
                        .foregroundColor(.orange)
                }

            case .completed(let fileURL):
                HStack(spacing: 12) {
                    Button(action: { onPlay(fileURL) }) {
                        Label("再生", systemImage: "play.circle.fill")
                            .font(.subheadline)
                            .bold()
                            .foregroundColor(.blue)
                    }

                    Spacer()

                    Button(action: { onShare(fileURL) }) {
                        Label("保存 / 共有", systemImage: "square.and.arrow.up")
                            .font(.subheadline)
                            .foregroundColor(.green)
                    }
                }
                .buttonStyle(BorderlessButtonStyle())
                .padding(.top, 4)

            case .failed(let error):
                Text("エラー: \(error)")
                    .font(.caption)
                    .foregroundColor(.red)

            case .pending:
                Text("準備中...")
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
        }
        .padding(.vertical, 4)
    }

    @ViewBuilder
    private var statusBadge: some View {
        switch item.status {
        case .completed:
            Text("完了")
                .font(.caption2)
                .bold()
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
                .background(Color.green.opacity(0.2))
                .foregroundColor(.green)
                .cornerRadius(6)
        case .downloading, .combining:
            Text("処理中")
                .font(.caption2)
                .bold()
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
                .background(Color.blue.opacity(0.2))
                .foregroundColor(.blue)
                .cornerRadius(6)
        case .failed:
            Text("失敗")
                .font(.caption2)
                .bold()
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
                .background(Color.red.opacity(0.2))
                .foregroundColor(.red)
                .cornerRadius(6)
        case .pending:
            EmptyView()
        }
    }
}

// MARK: - Helpers for iOS Share Sheet & Player
extension URL: Identifiable {
    public var id: String { self.absoluteString }
}

struct ActivityViewController: UIViewControllerRepresentable {
    var activityItems: [Any]

    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: activityItems, applicationActivities: nil)
    }

    func updateUIViewController(_ uiViewController: UIActivityViewController, context: Context) {}
}

struct VideoPlayerView: View {
    let url: URL
    @Environment(\.presentationMode) var presentationMode

    var body: some View {
        ZStack(alignment: .topTrailing) {
            VideoPlayer(player: AVPlayer(url: url))
                .edgesIgnoringSafeArea(.all)

            Button(action: { presentationMode.wrappedValue.dismiss() }) {
                Image(systemName: "xmark.circle.fill")
                    .font(.system(size: 32))
                    .foregroundColor(.white)
                    .padding()
            }
        }
    }
}
