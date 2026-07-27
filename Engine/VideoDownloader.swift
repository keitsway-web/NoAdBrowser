import Foundation
import Combine

public class VideoDownloader: ObservableObject {
    public static let shared = VideoDownloader()

    @Published public var downloads: [DownloadItem] = []

    private let fileManager = FileManager.default

    private init() {}

    /// Main entry point to download a video given its resolution and type.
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
            downloadHLSStream(item: initialItem, playlistURL: resolution.playlistURL)
        }
    }

    // MARK: - Direct MP4 Download
    private func downloadDirectMP4(item: DownloadItem) {
        updateStatus(id: item.id, status: .downloading(progress: 0.05))

        let destinationURL = getDocumentsDirectory().appendingPathComponent("\(item.title).mp4")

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
            } catch {
                self.updateStatus(id: item.id, status: .failed(error: error.localizedDescription))
            }
        }

        task.resume()
    }

    // MARK: - HLS (.m3u8) Stream Download & Merge
    private func downloadHLSStream(item: DownloadItem, playlistURL: URL) {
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

                self.downloadAndCombineSegments(item: item, segmentURLs: segmentURLs)
            }
        }
    }

    private func downloadAndCombineSegments(item: DownloadItem, segmentURLs: [URL]) {
        let totalCount = Double(segmentURLs.count)
        var downloadedDataMap: [Int: Data] = [:]
        let lock = NSLock()
        let group = DispatchGroup()
        var completedCount = 0

        // Temp directory for TS segments
        let tempDir = fileManager.temporaryDirectory.appendingPathComponent(item.id.uuidString)
        try? fileManager.createDirectory(at: tempDir, withIntermediateDirectories: true, attributes: nil)

        for (index, segmentURL) in segmentURLs.enumerated() {
            group.enter()
            let task = URLSession.shared.dataTask(with: segmentURL) { data, response, error in
                defer { group.leave() }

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
        }

        group.notify(queue: .global(qos: .userInitiated)) {
            self.updateStatus(id: item.id, status: .combining)

            let outputURL = self.getDocumentsDirectory().appendingPathComponent("\(item.title)_\(item.resolutionName.replacingOccurrences(of: " ", with: "_")).mp4")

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

            // Write segments sequentially
            for i in 0..<segmentURLs.count {
                if let segmentData = downloadedDataMap[i] {
                    fileHandle.write(segmentData)
                }
            }

            self.updateStatus(id: item.id, status: .completed(fileURL: outputURL))
        }
    }

    // MARK: - Helpers
    private func updateStatus(id: UUID, status: DownloadStatus) {
        DispatchQueue.main.async {
            if let idx = self.downloads.firstIndex(where: { $0.id == id }) {
                self.downloads[idx].status = status
            }
        }
    }

    private func getDocumentsDirectory() -> URL {
        fileManager.urls(for: .documentDirectory, in: .userDomainMask)[0]
    }

    private func sanitizeFilename(_ text: String) -> String {
        let invalidCharacters = CharacterSet(charactersIn: ":/\\?%*|\"<>")
        let clean = text.components(separatedBy: invalidCharacters).joined(separator: "_")
        return clean.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "Video_\(Int(Date().timeIntervalSince1970))" : String(clean.prefix(50))
    }
}
