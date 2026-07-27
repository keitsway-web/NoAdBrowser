# NoAdBrowser - 広告無効化＆動画ダウンロード iOS ブラウザ (iOS 14.3+)

iPhone および iPad（iOS 14.3以上）で動作する、広告・悪質リダイレクト防止機能および動画ストリーム（m3u8/MP4）解析・解像度選択・MP4ダウンロード機能を備えたブラウザアプリです。

---

## 🌟 主な機能

1. **悪質なポップアップ・ポップアンダー・リダイレクトブロック (`AdBlocker.js`)**
   - 動画の再生ボタンを押した際などに別サイトへ飛ばされる `window.open` や無断 `location` リダイレクトを徹底防止。
   - 画面全体を覆う透明なクリックジャック用オーバーレイ (`div`) を自動検知して除去。

2. **カウントダウン・タイマー広告の自動スキップ (`TimerSkip.js`)**
   - 「X秒間スキップできません」というタイマーカウントダウンの即時完了・短縮。
   - 動画広告の自動加速＆「広告をスキップ」ボタンの自動クリック。

3. **動画解析・解像度選択・MP4ダウンロード機能 (`HLSParser.swift` / `VideoDownloader.swift`)**
   - ページ内の `.m3u8` (HLS) や `.mp4` 動画リンクを自動検出。
   - HLS Master Playlist を解析し、**1080p (FHD), 720p (HD), 480p, 360p** などの解像度を選択可能。
   - HLSセグメント (`.ts`) を並列ダウンロードして1つの `.mp4` ファイルとして結合保存。
   - iOSの「ファイル」アプリへの保存、またはカメラロール（写真ライブラリ）への保存・共有（Share Sheet）に対応。

4. **iPhone & iPad 完全対応 (iOS 14.3+)**
   - SwiftUI + WebKit (`WKWebView`) による高速動作。
   - iPhone（コンパクト表示）および iPad（マルチウィンドウ・ワイド表示）に最適化。

---

## 📁 ディレクトリ構造

```
iPhone iPad ブラウザ 広告飛ばない、ダウンロード機能/
├── App/
│   ├── NoAdBrowserApp.swift        // アプリケーションエントリーポイント (iOS 14.3 SwiftUI)
│   └── Info.plist                  // 権限設定（カメラロール保存、ファイル共有、ATSなど）
├── UserScripts/
│   ├── AdBlocker.js                // ポップアップ・リダイレクト・オーバーレイ除去
│   ├── TimerSkip.js                // 広告タイマースキップ＆動画広告スキップ
│   └── VideoDetector.js            // 動画URL (.m3u8 / .mp4) 検出エンジン
├── Engine/
│   ├── Models.swift                // 解像度、ダウンロード状態、タブモデル
│   ├── HLSParser.swift             // m3u8マスタープレイリストパース＆解像度抽出
│   ├── VideoDownloader.swift       // MP4/TSセグメントダウンロード＆結合エンジン
│   ├── ScriptInjector.swift        // UserScript インジェクション管理
│   └── BrowserWebView.swift        // WKWebView + MessageHandler SwiftUIラッパー
├── Views/
│   ├── MainBrowserView.swift       // メインブラウザUI (アドレスバー, タブ, 広告ブロックトグル)
│   ├── VideoDownloadModalView.swift// 解像度選択＆ダウンロード確認モーダル
│   └── DownloadManagerView.swift   // ダウンロード進行中・完了ファイル管理・再生画面
└── test_demo.html                  // 動作確認用デモページ
```

---

## 🛠 Xcode でのビルド＆実行手順

1. Xcode で **新規 iOS App プロジェクト**（Swift / SwiftUI / Minimum Deployment Target: **iOS 14.3**）を作成します。
2. 作成したプロジェクト内に上記の `App`, `UserScripts`, `Engine`, `Views` フォルダー内の `.swift` および `.js` ファイルを追加します。
3. `Info.plist` に必要な権限が設定されていることを確認し、実機（iPhone / iPad）またはシミュレータで実行します。
