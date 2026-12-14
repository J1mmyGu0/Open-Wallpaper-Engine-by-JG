import Foundation

@main
struct CoreChecks {
    static var checks = 0
    static func check(_ condition: @autoclosure () -> Bool, _ message: String) {
        precondition(condition(), message)
        checks += 1
    }

    static func main() async throws {
        check(SteamCmdSupport.isWorkshopID("123456789"), "numeric Workshop ID")
        for bad in ["", "0", "../123", "+quit", "１２３", "18446744073709551616"] {
            check(!SteamCmdSupport.isWorkshopID(bad), "reject invalid ID")
        }
        check(!SteamCmdSupport.isConsoleToken("x\nquit"), "reject console newline injection")
        check(!SteamCmdSupport.isConsoleToken("+quit"), "reject command token")
        check(!SteamCmdSupport.loginSucceeded("Update state OK\nFAILED login"), "updater OK is not login")
        check(SteamCmdSupport.loginSucceeded("Waiting for user info...OK"), "successful cached login")
        let success = "Success. Downloaded item 123 to \"/tmp/steam apps/123\" (42 bytes)"
        check(SteamCmdSupport.downloadSucceeded(success, id: "123"), "download success")
        check(!SteamCmdSupport.downloadSucceeded(success, id: "124"), "wrong item success rejected")
        check(SteamCmdSupport.reportedDownloadPaths(success).first?.path == "/tmp/steam apps/123", "path with spaces")

        let temp = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: temp) }
        let source = temp.appending(path: "source")
        let library = temp.appending(path: "library")
        try FileManager.default.createDirectory(at: source, withIntermediateDirectories: true)
        try Data(#"{"type":"video","file":"test.mp4","title":"Fixture","preview":"preview.jpg"}"#.utf8)
            .write(to: source.appending(path: "project.json"))
        try Data("first".utf8).write(to: source.appending(path: "test.mp4"))
        try SteamCmdSupport.importItem(from: source, id: "123", into: library)
        check(FileManager.default.fileExists(atPath: library.appending(path: "123/project.json").path), "import package")
        try Data("updated".utf8).write(to: source.appending(path: "test.mp4"))
        try SteamCmdSupport.importItem(from: source, id: "123", into: library)
        let updated = try String(contentsOf: library.appending(path: "123/test.mp4"), encoding: .utf8)
        check(updated == "updated", "replace old download with new files")
        try Data("{}".utf8).write(to: source.appending(path: "project.json"))
        do {
            try SteamCmdSupport.importItem(from: source, id: "123", into: library)
            preconditionFailure("Invalid package must fail")
        } catch { checks += 1 }
        let preserved = try String(contentsOf: library.appending(path: "123/test.mp4"), encoding: .utf8)
        check(preserved == "updated", "failed import preserves existing wallpaper")

        let api = WorkshopAPIService()
        let response = Data(#"{"response":{"publishedfiledetails":[{"publishedfileid":"123","title":"Fixture","consumer_app_id":431960,"file_size":"42","tags":[{"tag":"Everyone"}]},{"publishedfileid":"124","title":"Other app","consumer_app_id":10},{"publishedfileid":"125","title":"Removed","result":9}]}}"#.utf8)
        let items = try api.parseQueryResponse(response)
        check(items.count == 1 && items[0].fileSize == 42, "parse API strings and reject unrelated/removed items")
        let empty = try api.parseQueryResponse(Data(#"{"response":{"publishedfiledetails":[]}}"#.utf8))
        check(empty.isEmpty, "valid empty API result")
        do {
            _ = try api.parseQueryResponse(Data(#"{"error":"Unavailable"}"#.utf8))
            preconditionFailure("Malformed Steam response must fail")
        } catch { checks += 1 }
        check(WorkshopSortOrder.trending.queryTypeForSearch(hasText: true) == 12, "Steam text-search query type")

        func u32(_ value: UInt32) -> Data {
            var little = value.littleEndian
            return withUnsafeBytes(of: &little) { Data($0) }
        }
        let sceneData = Data(#"{"camera":{},"general":{},"objects":[]}"#.utf8)
        var pkg = u32(8) + Data("PKGV0013".utf8) + u32(1)
        pkg += u32(10) + Data("scene.json".utf8) + u32(0) + u32(UInt32(sceneData.count)) + sceneData
        let parser = try PKGParser(data: pkg)
        let scene = try parser.extractJSON(named: "scene.json", as: WEScene.self)
        check(scene?.objects.isEmpty == true, "parse valid PKG and scene JSON")
        check(parser.extractFile(named: "missing.json") == nil, "missing package entry")
        let sliced = Data((Data([0, 1]) + pkg).dropFirst(2))
        let slicedParser = try PKGParser(data: sliced)
        check(slicedParser.extractFile(named: "scene.json") == sceneData, "package data slices")
        for invalid in [Data(), Data(pkg.prefix(7)), Data(pkg.prefix(20))] {
            do { _ = try PKGParser(data: invalid); preconditionFailure("Truncated package must fail") }
            catch { checks += 1 }
        }
        try await checkSteamProcess(in: temp)
        print("PASS: \(checks) core checks")
    }

    @MainActor
    static func checkSteamProcess(in temp: URL) async throws {
        let fm = FileManager.default
        let source = temp.appending(path: "download with spaces/123")
        let library = temp.appending(path: "process-library")
        try fm.createDirectory(at: source, withIntermediateDirectories: true)
        try Data(#"{"type":"video","file":"test.mp4","title":"Process fixture","preview":"preview.jpg"}"#.utf8)
            .write(to: source.appending(path: "project.json"))
        let script = temp.appending(path: "fake-steamcmd.sh")
        let quotedSource = "'" + source.path.replacingOccurrences(of: "'", with: "'\\''") + "'"
        let shell = """
        #!/bin/sh
        if [ "$1" = "+login" ]; then
            if [ "$3" != "+workshop_download_item" ] || [ "$4" != "431960" ]; then exit 2; fi
            if [ "$5" = "123" ]; then
                printf 'Success. Downloaded item 123 to "%s" (42 bytes)\\n' \(quotedSource)
            else
                printf 'ERROR! Download failed\\n'
                exit 1
            fi
        else
            IFS= read -r command
            # This branch only succeeds when the credential command arrived on stdin.
            if [ "$command" != 'login "fixture" "fixture-password"' ]; then exit 3; fi
            printf 'Waiting for user info...OK\\n'
        fi
        """
        try shell.write(to: script, atomically: true, encoding: .utf8)
        try fm.setAttributes([.posixPermissions: 0o755], ofItemAtPath: script.path)
        let defaults = UserDefaults.standard
        let oldPath = defaults.object(forKey: "SteamCmdPath")
        let oldUsername = defaults.object(forKey: "SteamLastUsername")
        defer {
            defaults.set(oldPath, forKey: "SteamCmdPath")
            defaults.set(oldUsername, forKey: "SteamLastUsername")
        }
        let service = SteamCmdService(libraryDirectory: library)
        service.setCustomPath(script.path)
        service.login(username: "fixture", password: "fixture-password")
        for _ in 0..<200 {
            if !service.isLoggingIn { break }
            try await Task.sleep(nanoseconds: 50_000_000)
        }
        check(service.isLoggedIn, "SteamCMD authenticates through stdin")
        service.downloadWorkshopItem(workshopId: "123")
        for _ in 0..<200 {
            if service.downloadProgress["123"] == .completed { break }
            try await Task.sleep(nanoseconds: 50_000_000)
        }
        check(service.downloadProgress["123"] == .completed, "SteamCMD subprocess imports reported path")
        check(fm.fileExists(atPath: library.appending(path: "123/project.json").path), "download enters selected library")
        service.downloadWorkshopItem(workshopId: "124")
        for _ in 0..<200 {
            if case .failed = service.downloadProgress["124"] { break }
            try await Task.sleep(nanoseconds: 50_000_000)
        }
        if case .failed = service.downloadProgress["124"] { checks += 1 }
        else { preconditionFailure("SteamCMD failure must not appear completed") }
        check(!fm.fileExists(atPath: library.appending(path: "124").path), "failed download does not import")
    }
}
