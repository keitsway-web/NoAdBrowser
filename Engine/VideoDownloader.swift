import Foundation
import Combine

public class VideoDownloader: ObservableObject {
    public static let shared = VideoDownloader()

    @Published public var downloads: [DownloadItem] = []
    @Published public var localVideoFiles: [URL] = []

    public var remainingCount: Int {
        downloads.filter {
            if case .completed = $0.status { return false }
            if case .failed = $0.status { return false }
            return true
        }.count
    }

    public var activeProgress: Double {
        let activeItems = downloads.filter {
            if case .downloading = $0.status { return true }
            if case .combining = $0.status { return true }
            return false
        }
        guard !activeItems.isEmpty else { return 0.0 }
        
        let total = activeItems.reduce(0.0) { sum, item in
            switch item.status {
            case .downloading(let p): return sum + p
            case .combining: return sum + 0.95
            default: return sum
            }
        }
        return total / Double(activeItems.count)
    }

    private let fileManager = FileManager.default

    private init() {
        createVideosFolderIfNeeded()
        reloadLocalVideoFiles()
    }

    public func createVideosFolderIfNeeded() {
        let videosDir = getVideosDirectory()
        if !fileManager.fileExists(atPath: videosDir.path) {
            try? fileManager.createDirectory(at: videosDir, withIntermediateDirectories: true, attributes: nil)
        }
    }

    /// Reloads all video files inside Documents/Videos directory (including files placed by external apps)
    public func reloadLocalVideoFiles() {
        let videosDir = getVideosDirectory()
        let videoExtensions = ["mp4", "mov", "m4v", "m3u8", "ts"]

        do {
            let fileURLs = try fileManager.contentsOfDirectory(at: videosDir, includingPropertiesForKeys: nil)
            let filtered = fileURLs.filter { videoExtensions.contains($0.pathExtension.lowercased()) }
            DispatchQueue.main.async {
                self.localVideoFiles = filtered.sorted(by: { $0.lastPathComponent < $1.lastPathComponent })
            }
        } catch {
            print("Failed to load local video files:", error)
        }
    }

    public func startDownload(video: DetectedVideo, resolution: VideoResolution) {
        let cleanTitle = sanitizeFilename(video.pageTitle)
        let itemID = UUID()
        let initialItem = DownloadItem(
            id: itemID,
            title: cleanTitle,
            resolutionName: resolution.resolutionName,
            downloadURL: resolution.playlistURL,
            status: .pending
        )

        DispatchQueue.main.async {
            self.downloads.insert(initialItem, at: 0)
        }

        if video.type == .mp4 {
            downloadDirectMP4(item: initialItem)
        } else {
            downloadHLSStreamFast(item: initialItem, playlistURL: resolution.playlistURL)
        }
    }

    // MARK: - Direct MP4 Download
    private func downloadDirectMP4(item: DownloadItem) {
        updateStatus(id: item.id, status: .downloading(progress: 0.05))

        let destinationURL = getVideosDirectory().appendingPathComponent("\(item.title).mp4")

        let task = URLSession.shared.downloadTask(with: item.downloadURL) { localURL, response, error in
            if let error = error {
                self.updateStatus(id: item.id, status: .failed(error: error.localizedDescription))
                return
            }
            guard let localURL = localURL else {
                self.updateStatus(id: item.id, status: .failed(error: "Download failed"))
                return
            }

            do {
                if self.fileManager.fileExists(atPath: destinationURL.path) {
                    try self.fileManager.removeItem(at: destinationURL)
                }
                try self.fileManager.moveItem(at: localURL, to: destinationURL)
                self.updateStatus(id: item.id, status: .completed(fileURL: destinationURL))
                self.reloadLocalVideoFiles()
            } catch {
                self.updateStatus(id: item.id, status: .failed(error: error.localizedDescription))
            }
        }

        task.resume()
    }

    // MARK: - Ultra Fast Parallel HLS Segment Downloader (8 Concurrent Threads)
    private func downloadHLSStreamFast(item: DownloadItem, playlistURL: URL) {
        updateStatus(id: item.id, status: .downloading(progress: 0.02))

        HLSParser.shared.fetchSegmentURLs(playlistURL: playlistURL) { result in
            switch result {
            case .failure(let error):
                self.updateStatus(id: item.id, status: .failed(error: error.localizedDescription))

            case .success(let segmentURLs):
                if segmentURLs.isEmpty {
                    self.updateStatus(id: item.id, status: .failed(error: "No video segments found"))
                    return
                }

                self.downloadAndCombineSegmentsFast(item: item, segmentURLs: segmentURLs)
            }
        }
    }

    private func downloadAndCombineSegmentsFast(item: DownloadItem, segmentURLs: [URL]) {
        let totalCount = Double(segmentURLs.count)
        var downloadedDataMap: [Int: Data] = [:]
        let lock = NSLock()
        var completedCount = 0

        let queue = OperationQueue()
        queue.maxConcurrentOperationCount = 8 // Maximum 8 parallel segment downloads for ultra-fast speed

        let tempDir = fileManager.temporaryDirectory.appendingPathComponent(item.id.uuidString)
        try? fileManager.createDirectory(at: tempDir, withIntermediateDirectories: true, attributes: nil)

        let session = URLSession(configuration: .default)

        for (index, segmentURL) in segmentURLs.enumerated() {
            queue.addOperation {
                let semaphore = DispatchSemaphore(value: 0)
                let task = session.dataTask(with: segmentURL) { data, response, error in
                    defer { semaphore.signal() }

                    if let data = data {
                        lock.lock()
                        downloadedDataMap[index] = data
                        completedCount += 1
                        let progress = Double(completedCount) / totalCount * 0.9
                        self.updateStatus(id: item.id, status: .downloading(progress: progress))
                        lock.unlock()
                    }
                }
                task.resume()
                semaphore.wait()
            }
        }

        queue.waitUntilAllOperationsAreFinished()

        self.updateStatus(id: item.id, status: .combining)

        let outputURL = self.getVideosDirectory().appendingPathComponent("\(item.title)_\(item.resolutionName.replacingOccurrences(of: " ", with: "_")).mp4")

        if self.fileManager.fileExists(atPath: outputURL.path) {
            try? self.fileManager.removeItem(at: outputURL)
        }

        self.fileManager.createFile(atPath: outputURL.path, contents: nil, attributes: nil)

        guard let fileHandle = try? FileHandle(forWritingTo: outputURL) else {
            self.updateStatus(id: item.id, status: .failed(error: "Failed to create output video file"))
            return
        }

        defer {
            fileHandle.closeFile()
            try? self.fileManager.removeItem(at: tempDir)
        }

        for i in 0..<segmentURLs.count {
            if let segmentData = downloadedDataMap[i] {
                fileHandle.write(segmentData)
            }
        }

        self.updateStatus(id: item.id, status: .completed(fileURL: outputURL))
        self.reloadLocalVideoFiles()
    }

    private func updateStatus(id: UUID, status: DownloadStatus) {
        DispatchQueue.main.async {
            if let idx = self.downloads.firstIndex(where: { $0.id == id }) {
                self.downloads[idx].status = status
            }
            self.objectWillChange.send()
        }
    }

    public func getVideosDirectory() -> URL {
        let docs = fileManager.urls(for: .documentDirectory, in: .userDomainMask)[0]
        return docs.appendingPathComponent("Videos")
    }

    private func sanitizeFilename(_ text: String) -> String {
        let invalidCharacters = CharacterSet(charactersIn: ":/\\?%*|\"<>")
        let clean = text.components(separatedBy: invalidCharacters).joined(separator: "_")
        return clean.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "Video_\(Int(Date().timeIntervalSince1970))" : String(clean.prefix(50))
    }
}
