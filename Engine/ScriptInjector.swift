import Foundation
import WebKit

public class ScriptInjector {
    public static let shared = ScriptInjector()
    private init() {}

    /// Loads custom JavaScript files and injects them into WKUserContentController.
    public func injectScripts(into contentController: WKUserContentController, isAdBlockEnabled: Bool) {
        // Clear previous user scripts
        contentController.removeAllUserScripts()

        if isAdBlockEnabled {
            // 1. AdBlocker Script
            if let adBlockScript = loadScript(named: "AdBlocker") {
                let userScript = WKUserScript(
                    source: adBlockScript,
                    injectionTime: .atDocumentStart,
                    forMainFrameOnly: false
                )
                contentController.addUserScript(userScript)
            }

            // 2. TimerSkip Script
            if let timerSkipScript = loadScript(named: "TimerSkip") {
                let userScript = WKUserScript(
                    source: timerSkipScript,
                    injectionTime: .atDocumentEnd,
                    forMainFrameOnly: false
                )
                contentController.addUserScript(userScript)
            }
        }

        // 3. VideoDetector Script (Always Active for video downloads)
        if let videoDetectorScript = loadScript(named: "VideoDetector") {
            let userScript = WKUserScript(
                source: videoDetectorScript,
                injectionTime: .atDocumentEnd,
                forMainFrameOnly: false
            )
            contentController.addUserScript(userScript)
        }
    }

    private func loadScript(named name: String) -> String? {
        // Try loading from main bundle first, fallback to direct path
        if let path = Bundle.main.path(forResource: name, ofType: "js") {
            return try? String(contentsOfFile: path, encoding: .utf8)
        }
        
        // Fallback for local workspace directory structure
        let localPath = "UserScripts/\(name).js"
        if FileManager.default.fileExists(atPath: localPath) {
            return try? String(contentsOfFile: localPath, encoding: .utf8)
        }
        return nil
    }
}
