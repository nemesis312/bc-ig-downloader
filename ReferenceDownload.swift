import Foundation

struct InstagramPost {
    let shortcode: String
    let url: URL

    init(_ input: String) throws {
        let value = input.trimmingCharacters(in: .whitespacesAndNewlines)
        let address = value.contains("://") ? value : "https://" + value
        guard let parts = URLComponents(string: address),
              ["http", "https"].contains(parts.scheme?.lowercased() ?? ""),
              ["instagram.com", "www.instagram.com", "m.instagram.com"].contains(parts.host?.lowercased() ?? ""),
              parts.user == nil, parts.password == nil, parts.port == nil,
              let match = parts.percentEncodedPath.wholeMatch(of: /\/(p|reel|tv)\/([A-Za-z0-9_-]{1,64})\/?/)
        else {
            throw DownloadError.message("Paste a direct Instagram post or reel link.")
        }
        shortcode = String(match.2)
        url = URL(string: "https://www.instagram.com/\(match.1)/\(shortcode)/")!
    }
}

struct SavedReference {
    let folder: URL
    let count: Int
    var alreadySaved = false
}

enum SessionBrowser: String, CaseIterable {
    case chrome
    case firefox

    var name: String {
        switch self {
        case .chrome: "Chrome"
        case .firefox: "Firefox"
        }
    }

    var bundleIdentifier: String {
        switch self {
        case .chrome: "com.google.Chrome"
        case .firefox: "org.mozilla.firefox"
        }
    }
}

enum DownloadError: LocalizedError {
    case message(String)
    case signIn(String)
    var errorDescription: String? {
        switch self {
        case .message(let text), .signIn(let text): text
        }
    }
}

enum ReferenceDownload {
    static func save(
        _ post: InstagramPost, in destination: URL, cookies: URL?, browser: SessionBrowser? = nil,
        executable: URL? = nil
    ) throws -> SavedReference {
        let files = FileManager.default
        let target = destination.appendingPathComponent("Instagram-\(post.shortcode)", isDirectory: true)
        if files.fileExists(atPath: target.path) {
            return try existingReference(in: target)
        }

        guard let executable = executable ?? findDownloader() else {
            throw DownloadError.message("Install gallery-dl with Homebrew, then try again.\nRun brew install gallery-dl in Terminal.")
        }
        let staging = destination.appendingPathComponent(".instagram-\(UUID().uuidString)", isDirectory: true)
        try files.createDirectory(at: staging, withIntermediateDirectories: false)
        defer { try? files.removeItem(at: staging) }

        let task = Process()
        task.executableURL = executable
        let sessionArguments: [String]
        if let browser {
            sessionArguments = ["--cookies-from-browser", "\(browser.rawValue)/.instagram.com"]
        } else {
            sessionArguments = cookies.map { ["--cookies", $0.path] } ?? []
        }
        task.arguments = [
            "--config-ignore", "--no-input", "-D", ".", "-f", "{num:02}.{extension}",
            "-o", "cache.file=:memory:", "-o", "extractor.instagram.videos=merged",
            "-o", "extractor.cookies-update=false"
        ] + sessionArguments + [post.url.absoluteString]
        task.currentDirectoryURL = staging
        task.standardInput = FileHandle.nullDevice
        let output = Pipe()
        task.standardOutput = output
        task.standardError = output
        try task.run()
        let log = String(decoding: output.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self)
        task.waitUntilExit()

        guard task.terminationStatus == 0,
              !log.localizedCaseInsensitiveContains("Missing media in post"),
              !log.localizedCaseInsensitiveContains("Failed to download"),
              let count = try mediaCount(in: staging)
        else {
            let lowerLog = log.lowercased()
            if lowerLog.contains("429") || lowerLog.contains("rate limit") {
                throw DownloadError.message("Instagram is limiting requests. Try again later.")
            }
            if let browser, lowerLog.contains("cookies database") ||
                lowerLog.contains("find-generic-password") || lowerLog.contains("could not be decrypted") {
                throw DownloadError.signIn("Couldn’t read \(browser.name)’s Instagram session. Try the other browser or choose a cookies file.")
            }
            if lowerLog.contains("login") || lowerLog.contains("cookies") ||
                lowerLog.contains("challenge page") || lowerLog.firstMatch(of: /\b(401|403)\b/) != nil {
                if let browser {
                    throw DownloadError.signIn("Couldn’t access the post using \(browser.name). Open the post in \(browser.name), confirm it’s visible while signed in, then retry.")
                }
                if cookies != nil {
                    throw DownloadError.signIn("Instagram didn’t accept this session file. Choose your signed-in browser or a current Instagram cookies file.")
                }
                throw DownloadError.signIn("Instagram denied access. Choose the browser where you’re signed in, then click Save Post again.")
            }
            throw DownloadError.message("Couldn’t save the complete post. Check the link and your connection, then try again.")
        }

        let encoder = PropertyListEncoder()
        encoder.outputFormat = .xml
        let source = try encoder.encode(["URL": post.url.absoluteString])
        try source.write(to: staging.appendingPathComponent("Original post.webloc"), options: .atomic)
        do {
            try files.moveItem(at: staging, to: target)
        } catch {
            if files.fileExists(atPath: target.path) {
                return try existingReference(in: target)
            }
            throw error
        }
        return SavedReference(folder: target, count: count)
    }

    private static func existingReference(in folder: URL) throws -> SavedReference {
        if FileManager.default.fileExists(atPath: folder.appendingPathComponent("Original post.webloc").path),
           let count = try mediaCount(in: folder) {
            return SavedReference(folder: folder, count: count, alreadySaved: true)
        }
        throw DownloadError.message("A folder with this post’s name already exists. Choose another destination or rename the existing folder.")
    }

    private static func mediaCount(in folder: URL) throws -> Int? {
        let files = try FileManager.default.contentsOfDirectory(
            at: folder, includingPropertiesForKeys: [.isRegularFileKey, .fileSizeKey]
        )
        let numbers = try files.compactMap { file -> Int? in
            guard ["jpg", "jpeg", "png", "webp", "avif", "gif", "mp4", "mov", "webm"].contains(file.pathExtension.lowercased()),
                  let number = Int(file.deletingPathExtension().lastPathComponent)
            else { return nil }
            let values = try file.resourceValues(forKeys: [.isRegularFileKey, .fileSizeKey])
            return values.isRegularFile == true && (values.fileSize ?? 0) > 0 ? number : nil
        }.sorted()
        guard !numbers.isEmpty,
              numbers == Array(1...numbers.count),
              !files.contains(where: { $0.pathExtension == "part" })
        else { return nil }
        return numbers.count
    }

    private static func findDownloader() -> URL? {
        let paths = ProcessInfo.processInfo.environment["PATH", default: ""]
            .split(separator: ":").map(String.init)
        return (["/opt/homebrew/bin", "/usr/local/bin"] + paths)
            .map { URL(fileURLWithPath: $0).appendingPathComponent("gallery-dl") }
            .first { FileManager.default.isExecutableFile(atPath: $0.path) }
    }
}
