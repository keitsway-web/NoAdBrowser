import SwiftUI

public struct VideoDownloadModalView: View {
    public let detectedVideo: DetectedVideo
    public var onSelectResolution: (VideoResolution) -> Void
    @Environment(\.presentationMode) var presentationMode

    public var body: some View {
        NavigationView {
            VStack(alignment: .leading, spacing: 16) {
                // Header Details
                HStack(spacing: 12) {
                    Image(systemName: "film.fill")
                        .font(.system(size: 32))
                        .foregroundColor(.blue)

                    VStack(alignment: .leading, spacing: 4) {
                        Text(detectedVideo.pageTitle)
                            .font(.headline)
                            .lineLimit(2)

                        Text(detectedVideo.type == .m3u8 ? "HLS ストリーム (.m3u8)" : "MP4 動画ファイル")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                }
                .padding()
                .background(Color(UIColor.secondarySystemBackground))
                .cornerRadius(12)

                Text("ダウンロードの解像度を選択")
                    .font(.title3)
                    .bold()
                    .padding(.horizontal)

                // Resolution List
                List {
                    if detectedVideo.availableResolutions.isEmpty {
                        HStack {
                            ProgressView()
                            Text("解像度を解析中...")
                                .foregroundColor(.secondary)
                        }
                    } else {
                        ForEach(detectedVideo.availableResolutions) { res in
                            Button(action: {
                                onSelectResolution(res)
                                presentationMode.wrappedValue.dismiss()
                            }) {
                                HStack {
                                    VStack(alignment: .leading, spacing: 4) {
                                        Text(res.resolutionName)
                                            .font(.body)
                                            .bold()

                                        if res.width > 0 && res.height > 0 {
                                            Text("\(res.width) x \(res.height)")
                                                .font(.caption)
                                                .foregroundColor(.secondary)
                                        }
                                    }

                                    Spacer()

                                    Image(systemName: "arrow.down.circle.fill")
                                        .font(.title2)
                                        .foregroundColor(.blue)
                                }
                                .padding(.vertical, 4)
                            }
                        }
                    }
                }
                .listStyle(PlainListStyle())
            }
            .navigationTitle("動画ダウンロード")
            .navigationBarItems(trailing: Button("キャンセル") {
                presentationMode.wrappedValue.dismiss()
            })
        }
    }
}
