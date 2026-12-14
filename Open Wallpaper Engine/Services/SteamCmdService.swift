// Adapted from Unayung/wallpaper-engine-mac, aa29a89, GPL-3.0.
import Foundation
import Combine
import Darwin

class SteamCmdService: ObservableObject {
    @Published var steamCmdPath: String?
    @Published var isLoggedIn = false
    @Published var steamUsername = ""
    @Published var loginError: String?
    @Published var isLoggingIn = false
    @Published var pathError: String?
    @Published var downloadProgress: [String: DownloadState] = [:]

    enum DownloadState: Equatable {
        case downloading(status: String)
        case completed
        case failed(String)
    }

    private static let lastUsernameKey = "SteamLastUsername"
    // SteamCMD shares its session/cache: never run two instances concurrently.
    private let worker = DispatchQueue(label: "jg.steamcmd", qos: .userInitiated)
    private let libraryDirectory: URL?
    var isInstalled: Bool { steamCmdPath != nil }

    init(libraryDirectory: URL? = nil) {
        self.libraryDirectory = libraryDirectory
        detectSteamCmd()
    }

    func detectSteamCmd() {
        let home = FileManager.default.homeDirectoryForCurrentUser.path
        let custom = UserDefaults.standard.string(forKey: "SteamCmdPath")
        let environmentPaths = (ProcessInfo.processInfo.environment["PATH"] ?? "")
            .split(separator: ":").map { "\($0)/steamcmd" }
        let candidates = [custom].compactMap { $0 } + [
            "/opt/homebrew/bin/steamcmd", "/usr/local/bin/steamcmd", "/usr/bin/steamcmd",
            "\(home)/steamcmd/steamcmd.sh", "\(home)/steamcmd/steamcmd",
            "\(home)/Downloads/steamcmd/steamcmd.sh",
            "\(home)/Library/Application Support/Steam/steamcmd/steamcmd.sh"
        ] + environmentPaths
        steamCmdPath = candidates.first { FileManager.default.isExecutableFile(atPath: $0) }
        if let saved = UserDefaults.standard.string(forKey: Self.lastUsernameKey) {
            steamUsername = saved
        }
    }

    func setCustomPath(_ path: String) {
        guard FileManager.default.isExecutableFile(atPath: path) else {
            pathError = "Select an executable steamcmd or steamcmd.sh file."
            return
        }
        pathError = nil
        steamCmdPath = path
        isLoggedIn = false
        UserDefaults.standard.set(path, forKey: "SteamCmdPath")
    }

    func login(username: String, password: String, guardCode: String? = nil) {
        authenticate(username: username, password: password, guardCode: guardCode)
    }

    func loginWithCachedSession(username: String) {
        authenticate(username: username, password: nil, guardCode: nil)
    }

    private func authenticate(username: String, password: String?, guardCode: String?) {
        guard let path = steamCmdPath, !isLoggingIn else { return }
        let tokens = [username] + [password, guardCode].compactMap { $0 }.filter { !$0.isEmpty }
        guard !username.isEmpty, tokens.allSatisfy(SteamCmdSupport.isConsoleToken) else {
            loginError = "Credentials cannot contain quotes or line breaks."
            return
        }
        isLoggingIn = true
        isLoggedIn = false
        loginError = nil
        steamUsername = username
        // Send credentials through stdin, never command-line arguments or logs.
        let console = "login " + tokens.map { "\"\($0)\"" }.joined(separator: " ") + "\nquit\n"
        worker.async {
            let result = Self.run(path: path, arguments: [], input: console, timeout: 120)
            DispatchQueue.main.async {
                self.isLoggingIn = false
                if result.exitCode == 0 && SteamCmdSupport.loginSucceeded(result.output) {
                    self.isLoggedIn = true
                    UserDefaults.standard.set(username, forKey: Self.lastUsernameKey)
                } else if result.output.localizedCaseInsensitiveContains("Steam Guard")
                            || result.output.localizedCaseInsensitiveContains("two-factor") {
                    self.loginError = "Steam Guard required. Enter a fresh code or approve in the Steam app and retry."
                } else {
                    self.loginError = "Steam login failed or timed out. Check your credentials and Steam Guard, then retry."
                }
            }
        }
    }

    func downloadWorkshopItem(workshopId: String) {
        guard let path = steamCmdPath, isLoggedIn,
              SteamCmdSupport.isWorkshopID(workshopId) else { return }
        if case .downloading = downloadProgress[workshopId] { return }
        let username = steamUsername
        let library = libraryDirectory ?? FileManager.default.wallpapersDirectory
        downloadProgress[workshopId] = .downloading(status: "Queued...")
        worker.async {
            let result = Self.run(path: path, arguments: [
                "+login", username, "+workshop_download_item", "431960", workshopId, "validate", "+quit"
            ], timeout: 1800) { output in
                guard let status = SteamCmdSupport.progress(output) else { return }
                DispatchQueue.main.async { self.downloadProgress[workshopId] = .downloading(status: status) }
            }
            do {
                // Never import a stale cached directory after a failed download.
                guard result.exitCode == 0, SteamCmdSupport.downloadSucceeded(result.output, id: workshopId) else {
                    throw SteamCmdFailure.message("SteamCMD could not download this item. Check login, ownership of Wallpaper Engine, and item availability; then retry.")
                }
                DispatchQueue.main.async { self.downloadProgress[workshopId] = .downloading(status: "Importing...") }
                let source = try Self.findDownloadedItem(path: path, id: workshopId, output: result.output)
                try SteamCmdSupport.importItem(from: source, id: workshopId, into: library)
                DispatchQueue.main.async {
                    self.downloadProgress[workshopId] = .completed
                    NotificationCenter.default.post(name: .workshopLibraryDidChange, object: nil)
                }
            } catch {
                DispatchQueue.main.async { self.downloadProgress[workshopId] = .failed(error.localizedDescription) }
            }
        }
    }

    private static func findDownloadedItem(path: String, id: String, output: String) throws -> URL {
        let home = FileManager.default.homeDirectoryForCurrentUser
        let cmd = URL(fileURLWithPath: path).resolvingSymlinksInPath().deletingLastPathComponent()
        var candidates = SteamCmdSupport.reportedDownloadPaths(output)
        for root in [cmd, URL(fileURLWithPath: path).deletingLastPathComponent(),
                     home.appending(path: "Library/Application Support/Steam"), home.appending(path: "Steam")] {
            candidates.append(root.appending(path: "steamapps/workshop/content/431960/\(id)"))
        }
        guard let item = candidates.first(where: {
            $0.lastPathComponent == id && FileManager.default.fileExists(atPath: $0.appending(path: "project.json").path)
        }) else { throw SteamCmdFailure.message("Download finished, but no matching wallpaper package was found.") }
        return item
    }

    // Drain stdout on a separate queue, serialize output, and bound every process.
    private static func run(path: String, arguments: [String], input: String? = nil,
                                        timeout: TimeInterval, progress: ((String) -> Void)? = nil) -> (output: String, exitCode: Int32) {
        let process = Process()
        let pipe = Pipe()
        let stdin = Pipe()
        process.executableURL = URL(fileURLWithPath: path)
        process.arguments = arguments
        process.standardOutput = pipe
        process.standardError = pipe
        if input == nil { process.standardInput = FileHandle.nullDevice }
        else { process.standardInput = stdin }
        let finished = DispatchSemaphore(value: 0)
        process.terminationHandler = { _ in finished.signal() }
        do { try process.run() } catch { return ("", -1) }
        let buffer = SteamCmdOutputBuffer()
        let reader = DispatchGroup()
        reader.enter()
        DispatchQueue.global(qos: .utility).async {
            defer { reader.leave() }
            while true {
                let data = pipe.fileHandleForReading.availableData
                if data.isEmpty { break }
                buffer.append(data)
                if let text = String(data: data, encoding: .utf8) { progress?(text) }
            }
        }
        if let input = input {
            try? stdin.fileHandleForWriting.write(contentsOf: Data(input.utf8))
            try? stdin.fileHandleForWriting.close()
        }
        let timedOut = finished.wait(timeout: .now() + timeout) == .timedOut
        if timedOut {
            process.terminate()
            if finished.wait(timeout: .now() + 3) == .timedOut {
                kill(process.processIdentifier, SIGKILL)
                _ = finished.wait(timeout: .now() + 3)
            }
        }
        _ = reader.wait(timeout: .now() + 5)
        return (buffer.text, timedOut ? -1 : process.terminationStatus)
    }
}

private final class SteamCmdOutputBuffer {
    private let lock = NSLock()
    private var data = Data()
    func append(_ chunk: Data) { lock.lock(); defer { lock.unlock() }; data.append(chunk) }
    var text: String { lock.lock(); defer { lock.unlock() }; return String(decoding: data, as: UTF8.self) }
}

extension Notification.Name {
    static let workshopLibraryDidChange = Notification.Name("JGWorkshopLibraryDidChange")
}
