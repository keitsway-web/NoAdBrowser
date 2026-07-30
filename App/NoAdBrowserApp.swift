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

                // App Switcher Privacy Shield
                if showPrivacyShield {
                    ZStack {
                        Color.black.edgesIgnoringSafeArea(.all)
                        VStack(spacing: 16) {
                            Image(systemName: "shield.fill")
                                .font(.system(size: 64))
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

                // Face ID / Touch ID Lock Screen
                if !isAuthenticated {
                    ZStack {
                        Color.black.edgesIgnoringSafeArea(.all)
                        VStack(spacing: 24) {
                            Image(systemName: "faceid")
                                .font(.system(size: 72))
                                .foregroundColor(.blue)

                            Text("NoAdBrowser")
                                .font(Font.title.weight(.bold))
                                .foregroundColor(.white)

                            Text("ロックを解除して安全に閲覧を開始します")
                                .font(.subheadline)
                                .foregroundColor(.secondary)

                            Button(action: {
                                authenticateUser()
                            }) {
                                HStack(spacing: 8) {
                                    Image(systemName: "lock.open.fill")
                                    Text("Face ID でロック解除")
                                }
                                .font(Font.body.weight(.bold))
                                .foregroundColor(.white)
                                .padding(.horizontal, 28)
                                .padding(.vertical, 14)
                                .background(Color.blue)
                                .cornerRadius(12)
                            }
                        }
                    }
                    .onAppear {
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
                            authenticateUser()
                        }
                    }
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
                        // Keep lock screen and allow manual retry button
                        self.isAuthenticated = false
                    }
                }
            }
        } else {
            // Fallback for devices/simulators without biometrics
            DispatchQueue.main.async {
                self.isAuthenticated = true
            }
        }
    }
}
