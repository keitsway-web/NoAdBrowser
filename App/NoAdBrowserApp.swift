import SwiftUI
import LocalAuthentication

@main
struct NoAdBrowserApp: App {
    @Environment(\.scenePhase) var scenePhase
    @State private var isAuthenticated: Bool = false
    @State private var showPrivacyShield: Bool = false

    var body: some Scene {
        WindowGroup {
            ZStack {
                // Main Application UI
                MainBrowserView()
                    .preferredColorScheme(.dark)

                // App Switcher Privacy Shield (Hides thumbnail when in multitask switcher)
                if showPrivacyShield {
                    ZStack {
                        Color.black.edgesIgnoringSafeArea(.all)
                        VStack(spacing: 16) {
                            Image(uiImage: UIImage(named: "AppIcon") ?? UIImage(systemName: "shield.fill")!)
                                .resizable()
                                .aspectRatio(contentMode: .fit)
                                .frame(width: 80, height: 80)
                                .foregroundColor(.blue)

                            Text("NoAdBrowser")
                                .font(Font.title2.weight(.bold))
                                .foregroundColor(.white)

                            Text("プライバシー保護中")
                                .font(.caption)
                                .foregroundColor(.secondary)
                        }
                    }
                    .transition(.opacity)
                }

                // Face ID / Touch ID Authentication Lock Screen
                if !isAuthenticated {
                    ZStack {
                        Color(UIColor.systemBackground).edgesIgnoringSafeArea(.all)
                        VStack(spacing: 20) {
                            Image(systemName: "faceid")
                                .font(.system(size: 72))
                                .foregroundColor(.blue)

                            Text("NoAdBrowser ロック中")
                                .font(Font.title2.weight(.bold))

                            Text("アプリを開くには Face ID / Touch ID 認証が必要です。")
                                .font(.caption)
                                .foregroundColor(.secondary)

                            Button(action: authenticateUser) {
                                Label("Face ID でロック解除", systemImage: "lock.open.fill")
                                    .font(Font.body.weight(.bold))
                                    .foregroundColor(.white)
                                    .padding(.horizontal, 24)
                                    .padding(.vertical, 12)
                                    .background(Color.blue)
                                    .cornerRadius(12)
                            }
                        }
                    }
                    .onAppear(perform: authenticateUser)
                }
            }
            .onChange(of: scenePhase) { newPhase in
                switch newPhase {
                case .inactive, .background:
                    withAnimation {
                        showPrivacyShield = true
                    }
                case .active:
                    withAnimation {
                        showPrivacyShield = false
                    }
                    if !isAuthenticated {
                        authenticateUser()
                    }
                @unknown default:
                    break
                }
            }
        }
    }

    private func authenticateUser() {
        let context = LAContext()
        var error: NSError?

        if context.canEvaluatePolicy(.deviceOwnerAuthenticationWithBiometrics, error: &error) {
            let reason = "NoAdBrowser の安全な閲覧データと動画フォルダを開くために Face ID 認証が必要です。"
            context.evaluatePolicy(.deviceOwnerAuthenticationWithBiometrics, localizedReason: reason) { success, authenticationError in
                DispatchQueue.main.async {
                    if success {
                        withAnimation {
                            self.isAuthenticated = true
                        }
                    } else {
                        self.isAuthenticated = false
                    }
                }
            }
        } else {
            // Fallback for devices without Face ID / Passcode
            DispatchQueue.main.async {
                self.isAuthenticated = true
            }
        }
    }
}
