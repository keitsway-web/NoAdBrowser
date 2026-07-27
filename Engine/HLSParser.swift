import Foundation

public class HLSParser {
    public static let shared = HLSParser()
    private init() {}

    /// Parses a master .m3u8 playlist and returns available video resolutions.
    public func parseMasterPlaylist(url: URL, completion: @escaping (Result<[VideoResolution], Error>) -> Void) {
        let task = URLSession.shared.dataTask(with: url) { data, response, error in
            if let error = error {
                completion(.failure(error))
                return
            }
            guard let data = data, let content = String(data: data, encoding: .utf8) else {
                completion(.failure(NSError(domain: "HLSParser", code: -1, userInfo: [NSLocalizedDescriptionKey: "Invalid playlist data"])))
                return
            }

            var resolutions: [VideoResolution] = []
            let lines = content.components(separatedBy: .newlines)

            var currentWidth = 0
            var currentHeight = 0
            var currentBandwidth = 0

            for i in 0..<lines.count {
                let line = lines[i].trimmingCharacters(in: .whitespacesAndNewlines)

                if line.hasPrefix("#EXT-X-STREAM-INF:") {
                    // Extract Bandwidth & Resolution
                    currentBandwidth = self.extractAttribute(key: "BANDWIDTH", from: line) ?? 0
                    if let resString = self.extractStringAttribute(key: "RESOLUTION", from: line) {
                        let dims = resString.components(separatedBy: "x")
                        if dims.count == 2 {
                            currentWidth = Int(dims[0]) ?? 0
                            currentHeight = Int(dims[1]) ?? 0
                        }
                    }
                } else if !line.hasPrefix("#") && !line.isEmpty {
                    // This line is the segment/stream URL
                    var streamURL: URL?
                    if line.hasPrefix("http://") || line.hasPrefix("https://") {
                        streamURL = URL(string: line)
                    } else {
                        streamURL = URL(string: line, relativeTo: url)?.absoluteURL
                    }

                    if let targetURL = streamURL {
                        let name = self.resolutionLabel(width: currentWidth, height: currentHeight, bandwidth: currentBandwidth)
                        let res = VideoResolution(
                            resolutionName: name,
                            width: currentWidth,
                            height: currentHeight,
                            bandwidth: currentBandwidth,
                            playlistURL: targetURL
                        )
                        resolutions.append(res)
                    }

                    // Reset
                    currentWidth = 0
                    currentHeight = 0
                    currentBandwidth = 0
                }
            }

            // Fallback if master playlist contains only media segments directly
            if resolutions.isEmpty && content.contains("#EXTINF:") {
                let defaultRes = VideoResolution(
                    resolutionName: "Standard Quality",
                    width: 0,
                    height: 0,
                    bandwidth: 0,
                    playlistURL: url
                )
                resolutions.append(defaultRes)
            }

            // Sort resolutions by height / bandwidth descending
            resolutions.sort { $0.height > $1.height || $0.bandwidth > $1.bandwidth }
            completion(.success(resolutions))
        }
        task.resume()
    }

    /// Fetches all .ts segment URLs from a variant/media .m3u8 playlist.
    public func fetchSegmentURLs(playlistURL: URL, completion: @escaping (Result<[URL], Error>) -> Void) {
        let task = URLSession.shared.dataTask(with: playlistURL) { data, response, error in
            if let error = error {
                completion(.failure(error))
                return
            }
            guard let data = data, let content = String(data: data, encoding: .utf8) else {
                completion(.failure(NSError(domain: "HLSParser", code: -2, userInfo: [NSLocalizedDescriptionKey: "Failed to read variant playlist"])))
                return
            }

            var segmentURLs: [URL] = []
            let lines = content.components(separatedBy: .newlines)

            for line in lines {
                let trimmed = line.trimmingCharacters(in: .whitespacesAndNewlines)
                if !trimmed.hasPrefix("#") && !trimmed.isEmpty {
                    if trimmed.hasPrefix("http://") || trimmed.hasPrefix("https://") {
                        if let u = URL(string: trimmed) { segmentURLs.append(u) }
                    } else {
                        if let u = URL(string: trimmed, relativeTo: playlistURL)?.absoluteURL {
                            segmentURLs.append(u)
                        }
                    }
                }
            }

            completion(.success(segmentURLs))
        }
        task.resume()
    }

    // MARK: - Private Helpers
    private func extractAttribute(key: String, from line: String) -> Int? {
        guard let range = line.range(of: "\(key)=") else { return nil }
        let substring = line[range.upperBound...]
        let valueString = substring.prefix(while: { $0.isNumber })
        return Int(valueString)
    }

    private func extractStringAttribute(key: String, from line: String) -> String? {
        guard let range = line.range(of: "\(key)=") else { return nil }
        let substring = line[range.upperBound...]
        let valueString = substring.prefix(while: { $0 != "," && $0 != "\n" && $0 != "\r" })
        return String(valueString).replacingOccurrences(of: "\"", with: "")
    }

    private func resolutionLabel(width: Int, height: Int, bandwidth: Int) -> String {
        if height >= 1080 {
            return "1080p (FHD)"
        } else if height >= 720 {
            return "720p (HD)"
        } else if height >= 480 {
            return "480p (SD)"
        } else if height >= 360 {
            return "360p"
        } else if height > 0 {
            return "\(height)p"
        } else if bandwidth > 0 {
            let mbps = Double(bandwidth) / 1_000_000.0
            return String(format: "%.1f Mbps", mbps)
        }
        return "Auto / Best"
    }
}
