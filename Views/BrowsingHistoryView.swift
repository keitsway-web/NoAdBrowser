import SwiftUI
import WebKit

public struct BrowsingHistoryView: View {
    @Binding public var historyItems: [BrowsingHistoryItem]
    @Binding public var cacheClearMode: CacheClearMode
    public var onOpenURL: (URL) -> Void
    @Environment(\.presentationMode) var presentationMode

    public var body: some View {
        NavigationView {
            Form {
                Section(header: Text("キャッシュ ＆ データ自動削除設定")) {
                    Picker("削除モード", selection: $cacheClearMode) {
                        ForEach(CacheClearMode.allCases) { mode in
                            Text(mode.rawValue).tag(mode)
                        }
                    }

                    Button(action: clearAllBrowsingData) {
                        HStack {
                            Text("すべてのキャッシュ・クッキーを即時消去")
                                .foregroundColor(.red)
                            Spacer()
                            Image(systemName: "trash")
                                .foregroundColor(.red)
                        }
                    }
                }

                Section(header: Text("閲覧履歴 (\(historyItems.count)件)")) {
                    if historyItems.isEmpty {
                        Text("閲覧履歴はありません")
                            .foregroundColor(.secondary)
                    } else {
                        ForEach(historyItems) { item in
                            Button(action: {
                                if let url = URL(string: item.urlString) {
                                    onOpenURL(url)
                                    presentationMode.wrappedValue.dismiss()
                                }
                            }) {
                                VStack(alignment: .leading, spacing: 4) {
                                    Text(item.title)
                                        .font(Font.body.weight(.bold))
                                        .foregroundColor(.primary)
                                        .lineLimit(1)
                                    Text(item.urlString)
                                        .font(.caption)
                                        .foregroundColor(.secondary)
                                        .lineLimit(1)
                                }
                            }
                        }
                        .onDelete { offsets in
                            historyItems.remove(atOffsets: offsets)
                        }
                    }
                }
            }
            .navigationTitle("閲覧履歴 ＆ キャッシュ設定")
            .navigationBarItems(
                leading: Button("全履歴削除") {
                    historyItems.removeAll()
                }.foregroundColor(.red),
                trailing: Button("完了") {
                    presentationMode.wrappedValue.dismiss()
                }
            )
        }
    }

    private func clearAllBrowsingData() {
        let dataStore = WKWebsiteDataStore.default()
        let types = WKWebsiteDataStore.allWebsiteDataTypes()
        let dateFrom = Date(timeIntervalSince1970: 0)
        dataStore.removeData(ofTypes: types, modifiedSince: dateFrom) {
            print("Cleared all website caches, cookies, and data.")
        }
    }
}
