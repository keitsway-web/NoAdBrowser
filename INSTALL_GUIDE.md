# macOSなしでiPhone / iPadにNoAdBrowserアプリ(.ipa)を自動ビルド＆直接インストールする手順書

macOSやXcodeが無くても、**GitHub Actionsの無料クラウド**を使ってアプリを自動ビルドし、WindowsからiPhone / iPad に直接インストールして完全単体で動作させる手順です。

---

## 🛠️ Step 1. GitHubへのコードのアップロード（自動ビルド発火）

1. [GitHub](https://github.com/) にアクセスし、ログイン（アカウントがなければ無料作成）します。
2. 右上の「＋」→「New repository」をクリックし、リポジトリ名（例: `NoAdBrowser`）を入力して作成します。
3. Windows の PowerShell（現在のフォルダ）で以下のコマンドを実行します：

```powershell
git init
git add .
git commit -m "Initial commit of NoAdBrowser"
git branch -M main
git remote add origin https://github.com/<あなたのGitHubユーザー名>/NoAdBrowser.git
git push -u origin main
```

4. コマンドを実行してコードをプッシュすると、GitHubのクラウド上にある macOS が自動起動し、アプリのコンパイルと `.ipa` ファイルの作成が自動的に開始されます！

---

## 📦 Step 2. ビルド完了後に `.ipa` ファイルをダウンロード

1. 作成した GitHub リポジトリのページを開きます。
2. 上部タブの **「Actions」** をクリックします。
3. 実行中の `Build iOS Native App (.ipa)` を選び、緑色のチェックマーク（完了）になったらクリックします。
4. 画面下部の **「Artifacts」** にある **`NoAdBrowser-iOS-App`** をクリックして zip ファイルをダウンロード・解凍します（`NoAdBrowser.ipa` が入っています）。

---

## 📱 Step 3. Windows から iPhone / iPad にアプリをインストール

Windows から iOS に無料で IPA アプリを直接インストールできる安全な定番ツール **[Sideloadly](https://sideloadly.io/)** を使用します。

1. **Sideloadly のダウンロード**:
   - PC で [https://sideloadly.io/](https://sideloadly.io/) にアクセスし、Windows 用の Sideloadly をダウンロードしてインストールします。
2. **iPhone / iPad を PC に接続**:
   - USBケーブルで iPhone または iPad を Windows PC に接続します（「このコンピュータを信頼する」が表示されたら許可）。
3. **アプリのインストール**:
   - Sideloadly を起動します。
   - 先ほどダウンロードした **`NoAdBrowser.ipa`** を Sideloadly の画面上にドラッグ＆ドロップします。
   - **Apple ID** の欄にご自身の Apple ID（メールアドレス）を入力します。
   - **「Start」** ボタンをクリックします。
4. **信頼設定 (初回のみ)**:
   - インストール完了後、iPhone / iPad の **「設定」>「一般」>「VPNとデバイス管理」** を開きます。
   - ご自身の Apple ID をタップし、**「"〜"を信頼」** を選択します。

これで、自宅PCを起動し続ける必要もサーバーも不要で、**iPhone / iPad 単体でいつでもどこでも全機能が使えるようになります！**
