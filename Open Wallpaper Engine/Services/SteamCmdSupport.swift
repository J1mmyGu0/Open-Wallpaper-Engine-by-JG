import Foundation

enum SteamCmdFailure: LocalizedError {
    case message(String)
    var errorDescription: String? { if case .message(let message) = self { return message }; return nil }
}

enum SteamCmdSupport {
    static func isWorkshopID(_ value: String) -> Bool {
        !value.isEmpty && value.utf8.allSatisfy { (48...57).contains($0) } && UInt64(value).map { $0 > 0 } == true
    }

    static func isConsoleToken(_ value: String) -> Bool {
        !value.isEmpty && !value.contains(where: { $0 == "\"" || $0 == "\n" || $0 == "\r" || $0 == "\0" })
            && !value.hasPrefix("+")
    }

    static func loginSucceeded(_ output: String) -> Bool {
        let lower = output.lowercased()
        return !lower.contains("failed") && (lower.contains("logged in ok")
            || lower.contains("waiting for user info...ok") || lower.contains("waiting for user info... ok"))
    }

    static func downloadSucceeded(_ output: String, id: String) -> Bool {
        output.contains("Success. Downloaded item \(id) to ")
    }

    static func reportedDownloadPaths(_ output: String) -> [URL] {
        output.components(separatedBy: .newlines).compactMap { line in
            guard line.contains("Success. Downloaded item"), let start = line.range(of: " to \"") else { return nil }
            let rest = line[start.upperBound...]
            guard let end = rest.firstIndex(of: "\"") else { return nil }
            let path = String(rest[..<end])
            return path.hasPrefix("/") ? URL(fileURLWithPath: path) : nil
        }
    }

    static func progress(_ output: String) -> String? {
        let lower = output.lowercased()
        if lower.contains("success. downloaded item") { return "Download complete, importing..." }
        if lower.contains("validating") { return "Validating..." }
        if lower.contains("downloading") { return "Downloading..." }
        if lower.contains("logging in") || lower.contains("logged in") { return "Authenticating..." }
        return nil
    }

    static func importItem(from source: URL, id: String, into library: URL) throws {
        guard isWorkshopID(id) else { throw SteamCmdFailure.message("Invalid Workshop item ID.") }
        let fm = FileManager.default
        let data = try Data(contentsOf: source.appending(path: "project.json"))
        guard let project = try JSONSerialization.jsonObject(with: data) as? [String: Any],
              project["type"] is String, project["file"] is String,
              project["title"] is String, project["preview"] is String else {
            throw SteamCmdFailure.message("The downloaded item has no valid project.json.")
        }
        try fm.createDirectory(at: library, withIntermediateDirectories: true)
        let staging = library.appending(path: ".import-\(UUID().uuidString)")
        let backup = library.appending(path: ".backup-\(UUID().uuidString)")
        let destination = library.appending(path: id)
        defer { try? fm.removeItem(at: staging) }
        try fm.copyItem(at: source, to: staging)
        let exists = fm.fileExists(atPath: destination.path)
        if exists { try fm.moveItem(at: destination, to: backup) }
        do {
            try fm.moveItem(at: staging, to: destination)
        } catch {
            if exists { try? fm.moveItem(at: backup, to: destination) }
            throw error
        }
        if exists { try? fm.removeItem(at: backup) }
    }
}
