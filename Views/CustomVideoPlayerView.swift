import SwiftUI
import AVKit
import AVFoundation

public struct CustomVideoPlayerView: View {
    public let videoURL: URL
    public let title: String
    @Environment(\.presentationMode) var presentationMode

    @State private var player: AVPlayer? = nil
    @State private var isPlaying: Bool = true
    @State private var volume: Double = 1.0
    @State private var isShowingControls: Bool = true
    @State private var currentTime: Double = 0.0
    @State private var duration: Double = 1.0

    // Slow Motion Mode state
    @State private var isSlowMotionMode: Bool = false
    @State private var playbackRate: Float = 1.0

    // Toast Seek & Slow Motion Indicator
    @State private var modeToastText: String? = nil
    @State private var activeShareURL: URL? = nil

    public var body: some View {
        ZStack {
            Color.black.edgesIgnoringSafeArea(.all)

            // AVPlayer Layer with Tap Gestures
            if let player = player {
                VideoPlayerRepresentable(player: player)
                    .edgesIgnoringSafeArea(.all)
                    .highPriorityGesture(
                        // Triple Tap Gesture: Toggle Slow Motion Mode (0.5x <-> 1.0x)
                        TapGesture(count: 3)
                            .onEnded {
                                toggleSlowMotionMode()
                            }
                    )
                    .simultaneousGesture(
                        // Double Tap Gesture: -10s / +10s Seek
                        SpatialTapGesture(count: 2)
                            .onEnded { location in
                                let screenWidth = UIScreen.main.bounds.width
                                if location.x < screenWidth / 2 {
                                    seekBy(seconds: -10)
                                } else {
                                    seekBy(seconds: 10)
                                }
                            }
                    )
                    .simultaneousGesture(
                        // Single Tap Gesture: Pause / Resume & Toggle Controls (Preserves Slow Motion Rate)
                        TapGesture(count: 1)
                            .onEnded {
                                togglePlayPausePreservingRate()
                                withAnimation {
                                    isShowingControls.toggle()
                                }
                            }
                    )
            }

            // Toast Indicator Overlay (Slow Motion ON/OFF, Seek)
            if let toast = modeToastText {
                Text(toast)
                    .font(Font.title2.weight(.bold))
                    .foregroundColor(.white)
                    .padding(.horizontal, 24)
                    .padding(.vertical, 14)
                    .background(Color.black.opacity(0.8))
                    .cornerRadius(14)
                    .shadow(radius: 10)
                    .transition(.scale.combined(with: .opacity))
            }

            // Custom Player Overlay Controls
            if isShowingControls {
                playerControlsOverlay
            }
        }
        .onAppear {
            setupPlayer()
        }
        .onDisappear {
            player?.pause()
        }
        .sheet(item: $activeShareURL) { url in
            ActivityViewController(activityItems: [url])
        }
    }

    // MARK: - Player Controls Overlay
    private var playerControlsOverlay: some View {
        VStack {
            // Top Bar
            HStack(spacing: 16) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(Font.headline.weight(.bold))
                        .foregroundColor(.white)
                        .lineLimit(1)

                    if isSlowMotionMode {
                        Text("🐌 スロー再生中 (0.5x)")
                            .font(.caption2)
                            .foregroundColor(.yellow)
                    }
                }

                Spacer()

                // TV Cast (AirPlay Router)
                AirPlayRoutePickerRepresentable()
                    .frame(width: 32, height: 32)

                // Share Button
                Button(action: { activeShareURL = videoURL }) {
                    Image(systemName: "square.and.arrow.up")
                        .font(.title3)
                        .foregroundColor(.white)
                }

                // Close Button
                Button(action: { presentationMode.wrappedValue.dismiss() }) {
                    Image(systemName: "xmark.circle.fill")
                        .font(.title2)
                        .foregroundColor(.white)
                }
            }
            .padding()
            .background(LinearGradient(gradient: Gradient(colors: [Color.black.opacity(0.8), Color.clear]), startPoint: .top, endPoint: .bottom))

            Spacer()

            // Bottom Bar
            VStack(spacing: 8) {
                HStack(spacing: 8) {
                    Text(formatTime(currentTime))
                        .font(.caption)
                        .foregroundColor(.white)

                    Slider(value: Binding(get: { currentTime }, set: { newTime in
                        currentTime = newTime
                        player?.seek(to: CMTime(seconds: newTime, preferredTimescale: 1))
                    }), in: 0...max(1.0, duration))
                    .accentColor(.blue)

                    Text(formatTime(duration))
                        .font(.caption)
                        .foregroundColor(.white)
                }

                HStack(spacing: 16) {
                    // Left: 10s Seek Backward Button
                    Button(action: { seekBy(seconds: -10) }) {
                        Image(systemName: "gobackward.10")
                            .font(.title2)
                            .foregroundColor(.white)
                    }

                    // Left: Play / Pause Button
                    Button(action: togglePlayPausePreservingRate) {
                        Image(systemName: isPlaying ? "pause.fill" : "play.fill")
                            .font(.title2)
                            .foregroundColor(.white)
                    }

                    // Left: 10s Seek Forward Button
                    Button(action: { seekBy(seconds: 10) }) {
                        Image(systemName: "goforward.10")
                            .font(.title2)
                            .foregroundColor(.white)
                    }

                    // Left: Volume Slider
                    HStack(spacing: 6) {
                        Image(systemName: volume == 0 ? "speaker.slash.fill" : "speaker.wave.2.fill")
                            .font(.subheadline)
                            .foregroundColor(.white)

                        Slider(value: $volume, in: 0...1.0) { _ in
                            player?.volume = Float(volume)
                        }
                        .frame(width: 80)
                        .accentColor(.white)
                    }

                    Spacer()


                    // Right: Playback Rate Settings
                    Menu {
                        Section(header: Text("再生速度")) {
                            Button("0.5x (スロー)") { setRate(0.5) }
                            Button("1.0x (標準)") { setRate(1.0) }
                            Button("1.25x") { setRate(1.25) }
                            Button("1.5x") { setRate(1.5) }
                            Button("2.0x (倍速)") { setRate(2.0) }
                        }
                    } label: {
                        HStack(spacing: 4) {
                            Image(systemName: "gearshape.fill")
                                .font(.title3)
                                .foregroundColor(.white)
                            Text("\(String(format: "%.1fx", playbackRate))")
                                .font(Font.caption.weight(.bold))
                                .foregroundColor(isSlowMotionMode ? .yellow : .white)
                        }
                    }
                }
            }
            .padding()
            .background(LinearGradient(gradient: Gradient(colors: [Color.clear, Color.black.opacity(0.85)]), startPoint: .top, endPoint: .bottom))
        }
    }

    private func setupPlayer() {
        let newPlayer = AVPlayer(url: videoURL)
        self.player = newPlayer
        newPlayer.volume = Float(volume)
        newPlayer.play()
        isPlaying = true

        newPlayer.addPeriodicTimeObserver(forInterval: CMTime(seconds: 0.5, preferredTimescale: 600), queue: .main) { time in
            self.currentTime = time.seconds
            if let itemDuration = newPlayer.currentItem?.duration.seconds, !itemDuration.isNaN {
                self.duration = itemDuration
            }
        }
    }

    // Single Tap Toggle: Pause / Resume while keeping current playbackRate (including Slow Motion)
    private func togglePlayPausePreservingRate() {
        guard let p = player else { return }
        if isPlaying {
            p.pause()
            isPlaying = false
        } else {
            p.play()
            p.rate = playbackRate // Resume with active rate (e.g. 0.5x slow motion)
            isPlaying = true
        }
    }

    // Triple Tap Toggle: Toggle Slow Motion Mode (0.5x <-> 1.0x)
    private func toggleSlowMotionMode() {
        isSlowMotionMode.toggle()
        let targetRate: Float = isSlowMotionMode ? 0.5 : 1.0
        setRate(targetRate)

        showToast(isSlowMotionMode ? "🐌 スロー再生モード ON (0.5x)" : "▶ 標準再生モード ON (1.0x)")
    }

    private func seekBy(seconds: Double) {
        guard let p = player else { return }
        let targetTime = max(0, min(duration, currentTime + seconds))
        p.seek(to: CMTime(seconds: targetTime, preferredTimescale: 1))
        currentTime = targetTime

        showToast(seconds > 0 ? "⏩ +10秒" : "⏪ -10秒")
    }

    private func setRate(_ rate: Float) {
        playbackRate = rate
        isSlowMotionMode = (rate < 1.0)
        if isPlaying {
            player?.rate = rate
        }
    }

    private func showToast(_ text: String) {
        withAnimation {
            modeToastText = text
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) {
            withAnimation {
                modeToastText = nil
            }
        }
    }

    private func formatTime(_ seconds: Double) -> String {
        guard !seconds.isNaN && seconds >= 0 else { return "00:00" }
        let mins = Int(seconds) / 60
        let secs = Int(seconds) % 60
        return String(format: "%02d:%02d", mins, secs)
    }
}

// MARK: - AirPlay TV Cast Route Picker
public struct AirPlayRoutePickerRepresentable: UIViewRepresentable {
    public init() {}
    public func makeUIView(context: Context) -> AVRoutePickerView {
        let picker = AVRoutePickerView()
        picker.activeTintColor = .systemBlue
        picker.tintColor = .white
        return picker
    }
    public func updateUIView(_ uiView: AVRoutePickerView, context: Context) {}
}

// MARK: - Video Player UIViewController Wrapper
public struct VideoPlayerRepresentable: UIViewControllerRepresentable {
    public let player: AVPlayer

    public init(player: AVPlayer) {
        self.player = player
    }

    public func makeUIViewController(context: Context) -> AVPlayerViewController {
        let controller = AVPlayerViewController()
        controller.player = player
        controller.showsPlaybackControls = false
        controller.videoGravity = .resizeAspect
        return controller
    }

    public func updateUIViewController(_ uiViewController: AVPlayerViewController, context: Context) {
        uiViewController.player = player
    }
}

