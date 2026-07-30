import SwiftUI

public struct WebArchiveFolderView: View {
    @Binding public var archives: [WebArchiveItem]
    public var onOpenURL: (URL) -> Void
    @Environment(\.presentationMode) var presentationMode
    @State private var selectedArchive: WebArchiveItem? = nil

    public var body: some View {
        NavigationView {
            Group {
                if archives.isEmpty {
                    VStack(spacing: 16) {
                        Image(systemName: "camera.on.rectangle")
                            .font(.system(size: 64))
                            .foregroundColor(.gray)
                        Text("保存されたサイトの魚拓（アーカイブ）はありません")
                            .font(.headline)
                            .foregroundColor(.secondary)
                        Text("ブラウザメニューの「魚拓として保存」ボタンを押すと、URL付きでサイトをキャプチャできます。")
                            .font(.caption)
                            .foregroundColor(.secondary)
                            .multilineTextAlignment(.center)
                            .padding(.horizontal, 32)
                    }
                } else {
                    List {
                        ForEach(archives) { item in
                            ArchiveRow(item: item, onOpenURL: { url in
                                onOpenURL(url)
                                presentationMode.wrappedValue.dismiss()
                            }, onViewSnapshot: {
                                selectedArchive = item
                            })
                        }
                        .onDelete { offsets in
                            archives.remove(atOffsets: offsets)
                        }
                    }
                    .listStyle(InsetGroupedListStyle())
                }
            }
            .navigationTitle("サイトの魚拓フォルダ")
            .navigationBarItems(trailing: Button("完了") {
                presentationMode.wrappedValue.dismiss()
            })
            .sheet(item: $selectedArchive) { archive in
                ArchiveDetailView(archive: archive, onOpenURL: onOpenURL)
            }
        }
    }
}

struct ArchiveRow: View {
    let item: WebArchiveItem
    let onOpenURL: (URL) -> Void
    let onViewSnapshot: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: "doc.richtext")
                .font(.title2)
                .foregroundColor(.blue)

            VStack(alignment: .leading, spacing: 4) {
                Text(item.title)
                    .font(Font.body.weight(.bold))
                    .lineLimit(1)

                Text(item.urlString)
                    .font(.caption)
                    .foregroundColor(.blue)
                    .lineLimit(1)

                Text("保存日: \(String(item.savedDate.description.prefix(16)))")
                    .font(.caption2)
                    .foregroundColor(.secondary)

            }

            Spacer()

            Button("開く") {
                onViewSnapshot()
            }
            .font(.caption)
            .foregroundColor(.blue)
        }
        .padding(.vertical, 4)
    }
}

struct ArchiveDetailView: View {
    let archive: WebArchiveItem
    let onOpenURL: (URL) -> Void
    @Environment(\.presentationMode) var presentationMode

    var body: some View {
        NavigationView {
            VStack {
                VStack(alignment: .leading, spacing: 6) {
                    Text(archive.title)
                        .font(Font.headline.weight(.bold))
                    if let url = URL(string: archive.urlString) {
                        Button(action: {
                            onOpenURL(url)
                            presentationMode.wrappedValue.dismiss()
                        }) {
                            Text(archive.urlString)
                                .font(.caption)
                                .foregroundColor(.blue)
                                .lineLimit(1)
                        }
                    }
                }
                .padding()
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Color(UIColor.secondarySystemBackground))

                Spacer()
                Text("📷 魚拓スナップショット保存済み")
                    .font(.subheadline)
                    .foregroundColor(.secondary)
                Spacer()
            }
            .navigationTitle("魚拓詳細")
            .navigationBarItems(trailing: Button("閉じる") {
                presentationMode.wrappedValue.dismiss()
            })
        }
    }
}
