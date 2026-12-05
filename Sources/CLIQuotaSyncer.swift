import Foundation
import Darwin

// MARK: - Silent Background PTY Sync for Official `agy` CLI `statusLine`

actor CLIQuotaSyncer {
    private var isRunning = false

    /// Launches `agy` inside a hidden pseudo-terminal (no Terminal window),
    /// waits until the official `statusLine` bridge writes fresh `quota` JSON (~3-5s),
    /// then cleanly exits `agy`. Consumes zero prompt tokens.
    func syncOnce(timeout: TimeInterval = 14.0) async -> Bool {
        guard !isRunning else { return false }
        isRunning = true
        defer { isRunning = false }

        return await withCheckedContinuation { continuation in
            DispatchQueue.global(qos: .utility).async {
                let success = Self.runSyncBlocking(timeout: timeout)
                continuation.resume(returning: success)
            }
        }
    }

    private static func resolveAgyPath() -> String? {
        let fm = FileManager.default
        let home = fm.homeDirectoryForCurrentUser.path
        let candidates = [
            "\(home)/.local/bin/agy",
            "/opt/homebrew/bin/agy",
            "/usr/local/bin/agy",
            "/usr/bin/agy"
        ]
        for path in candidates where fm.isExecutableFile(atPath: path) {
            return path
        }
        return nil
    }

    private static func runSyncBlocking(timeout: TimeInterval) -> Bool {
        guard let agyPath = resolveAgyPath() else { return false }

        let fm = FileManager.default
        let homeURL = fm.homeDirectoryForCurrentUser
        let cacheURL = homeURL
            .appendingPathComponent("Library/Application Support/AntigravityMonitor/cli_status.json")

        let baselineModDate = (try? fm.attributesOfItem(atPath: cacheURL.path)[.modificationDate]) as? Date

        var masterFD: Int32 = -1
        var slaveFD: Int32 = -1
        var winSize = winsize(ws_row: 30, ws_col: 100, ws_xpixel: 0, ws_ypixel: 0)

        guard openpty(&masterFD, &slaveFD, nil, nil, &winSize) == 0 else {
            return false
        }

        // Make master non-blocking so draining TUI output never stalls the wait loop
        let flags = fcntl(masterFD, F_GETFL)
        if flags >= 0 {
            _ = fcntl(masterFD, F_SETFL, flags | O_NONBLOCK)
        }

        let slaveHandle = FileHandle(fileDescriptor: slaveFD, closeOnDealloc: false)
        let process = Process()
        process.executableURL = URL(fileURLWithPath: agyPath)
        process.currentDirectoryURL = homeURL

        var env = ProcessInfo.processInfo.environment
        env["TERM"] = "xterm-256color"
        let homePath = homeURL.path
        let existingPath = env["PATH"] ?? "/usr/bin:/bin:/usr/sbin:/sbin"
        if !existingPath.contains("\(homePath)/.local/bin") {
            env["PATH"] = "\(homePath)/.local/bin:/opt/homebrew/bin:/usr/local/bin:\(existingPath)"
        }
        process.environment = env
        process.standardInput = slaveHandle
        process.standardOutput = slaveHandle
        process.standardError = slaveHandle

        do {
            try process.run()
        } catch {
            close(slaveFD)
            close(masterFD)
            return false
        }

        // Parent no longer needs slave FD once child inherits it
        close(slaveFD)

        let startTime = Date()
        var synced = false
        var drainBuf = [UInt8](repeating: 0, count: 4096)

        while Date().timeIntervalSince(startTime) < timeout {
            // Drain PTY output to keep buffer from blocking TUI rendering
            while read(masterFD, &drainBuf, drainBuf.count) > 0 {}

            if let attrs = try? fm.attributesOfItem(atPath: cacheURL.path),
               let modDate = attrs[.modificationDate] as? Date {
                let isNewer = (baselineModDate == nil) || (modDate > baselineModDate!)
                if isNewer,
                   let data = try? Data(contentsOf: cacheURL),
                   let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                   let quota = obj["quota"] as? [String: Any],
                   !quota.isEmpty {
                    synced = true
                    break
                }
            }

            if !process.isRunning {
                break
            }

            Thread.sleep(forTimeInterval: 0.2)
        }

        // Cleanly exit `agy` (Ctrl+D Ctrl+D, then SIGTERM / SIGKILL fallback)
        if process.isRunning {
            var eofBytes: [UInt8] = [0x04, 0x04]
            _ = write(masterFD, &eofBytes, eofBytes.count)
            Thread.sleep(forTimeInterval: 0.25)
        }
        if process.isRunning {
            process.terminate()
            let waitUntil = Date().addingTimeInterval(1.5)
            while process.isRunning && Date() < waitUntil {
                while read(masterFD, &drainBuf, drainBuf.count) > 0 {}
                Thread.sleep(forTimeInterval: 0.1)
            }
        }
        if process.isRunning {
            kill(process.processIdentifier, SIGKILL)
        }

        close(masterFD)
        return synced
    }
}
