import Foundation

// MARK: - Video Quality & Stream Models
public struct VideoResolution: Identifiable, Hashable {
    public let id: String
    public let resolutionName: String // e.g., "1080p (FHD)", "720p (HD)", "480p", "Auto"
    public let width: Int
    public let height: Int
    public let bandwidth: Int
    public let playlistURL: URL

    public init(id: String = UUID().uuidString, resolutionName: String, width: Int, height: Int, bandwidth: Int, playlistURL: URL) {
        self.id = id
        self.resolutionName = resolutionName
        self.width = width
        self.height = height
        self.bandwidth = bandwidth
        self.playlistURL = playlistURL
    }
}

public enum VideoType: String, Codable {
    case m3u8
    case mp4
}

public struct DetectedVideo: Identifiable, Hashable {
    public let id: String
    public let pageTitle: String
    public let originalURL: URL
    public let type: VideoType
    public var availableResolutions: [VideoResolution]

    public init(id: String = UUID().uuidString, pageTitle: String, originalURL: URL, type: VideoType, availableResolutions: [VideoResolution] = []) {
        self.id = id
        self.pageTitle = pageTitle
        self.originalURL = originalURL
        self.type = type
        self.availableResolutions = availableResolutions
    }
}

// MARK: - Download Manager Models
public enum DownloadStatus: Equatable {
    case pending
    case downloading(progress: Double)
    case combining
    case completed(fileURL: URL)
    case failed(error: String)
}

public struct DownloadItem: Identifiable {
    public let id: UUID
    public let title: String
    public let resolutionName: String
    public let downloadURL: URL
    public var status: DownloadStatus
    public var bytesDownloaded: Int64
    public var totalBytes: Int64

    public init(id: UUID = UUID(), title: String, resolutionName: String, downloadURL: URL, status: DownloadStatus = .pending, bytesDownloaded: Int64 = 0, totalBytes: Int64 = 0) {
        self.id = id
        self.title = title
        self.resolutionName = resolutionName
        self.downloadURL = downloadURL
        self.status = status
        self.bytesDownloaded = bytesDownloaded
        self.totalBytes = totalBytes
    }
}

// MARK: - Web Browser Tab Model
public struct WebTab: Identifiable {
    public let id: UUID
    public var title: String
    public var url: URL?
    public var isLoading: Bool

    public init(id: UUID = UUID(), title: String = "新規タブ", url: URL? = URL(string: "https://www.google.com"), isLoading: Bool = false) {
        self.id = id
        self.title = title
        self.url = url
        self.isLoading = isLoading
    }
}
