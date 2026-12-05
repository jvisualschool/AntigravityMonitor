import Foundation
import Combine
import AppKit

// MARK: - Internal File Parsing Cache

private struct ParsedTranscriptRecord: Sendable {
    let conversationID: String
    let source: DataSourceKind
    let modifiedAt: Date
    let fileSize: Int64
    let title: String
    let latestModelID: String
    let firstTurnPromptTokens: Int
    let lastTurnTotalTokens: Int
    let turnCount: Int
    let turns: [TurnUsage]

    struct TurnUsage: Sendable {
        let timestamp: Date
        let inputTokens: Int
        let cacheReadTokens: Int
        let outputTokens: Int
    }

    var contextSnapshot: ContextWindowSnapshot {
        let windowSize = ModelCatalog.defaultContextWindowSize(for: latestModelID)
        let instructions = min(lastTurnTotalTokens, firstTurnPromptTokens)
        let conversation = max(0, lastTurnTotalTokens - instructions)
        return ContextWindowSnapshot(
            conversationID: conversationID,
            title: title,
            source: source,
            modelID: latestModelID,
            modelDisplayName: ModelCatalog.displayName(for: latestModelID),
            windowSize: windowSize,
            instructionsAndToolsTokens: instructions,
            conversationTokens: conversation,
            totalUsedTokens: lastTurnTotalTokens,
            updatedAt: modifiedAt,
            turnCount: turnCount
        )
    }
}

private struct ScanResult: Sendable {
    let recentContexts: [ContextWindowSnapshot]
    let activity: LocalActivityTotals
    let cliQuota: CLIQuotaSnapshot?
    let bridgeConfigured: Bool
}

// MARK: - Background Scanner Actor

private actor LogScanner {
    private var cache: [String: ParsedTranscriptRecord] = [:]

    private let isoWithFraction: ISO8601DateFormatter = {
        let f = ISO8601DateFormatter()
        f.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return f
    }()

    private let isoBasic: ISO8601DateFormatter = {
        let f = ISO8601DateFormatter()
        f.formatOptions = [.withInternetDateTime]
        return f
    }()

    func scan() -> ScanResult {
        let fm = FileManager.default
        let home = fm.homeDirectoryForCurrentUser

        let roots: [(URL, DataSourceKind)] = [
            (home.appendingPathComponent(".gemini/antigravity/brain"), .app),
            (home.appendingPathComponent(".gemini/antigravity-cli/brain"), .cli),
            (home.appendingPathComponent(".gemini/antigravity-ide/brain"), .ide)
        ]

        let now = Date()
        let cutoff7d = now.addingTimeInterval(-7 * 86_400)
        let cutoff5h = now.addingTimeInterval(-5 * 3_600)

        var seenPaths = Set<String>()
        var records: [ParsedTranscriptRecord] = []

        for (root, source) in roots {
            guard let dirs = try? fm.contentsOfDirectory(
                at: root,
                includingPropertiesForKeys: [.isDirectoryKey],
                options: [.skipsHiddenFiles]
            ) else { continue }

            for dir in dirs {
                let transcriptURL = dir
                    .appendingPathComponent(".system_generated")
                    .appendingPathComponent("logs")
                    .appendingPathComponent("transcript.jsonl")

                let path = transcriptURL.path
                guard let attrs = try? fm.attributesOfItem(atPath: path),
                      let modDate = attrs[.modificationDate] as? Date,
                      let sizeNum = attrs[.size] as? NSNumber else {
                    continue
                }

                // Skip stale transcripts older than 7 days to keep scanning fast
                if modDate < cutoff7d { continue }

                let fileSize = sizeNum.int64Value
                seenPaths.insert(path)

                if let cached = cache[path],
                   cached.modifiedAt == modDate,
                   cached.fileSize == fileSize {
                    records.append(cached)
                    continue
                }

                if let parsed = parseTranscript(
                    url: transcriptURL,
                    conversationID: dir.lastPathComponent,
                    source: source,
                    modifiedAt: modDate,
                    fileSize: fileSize
                ) {
                    cache[path] = parsed
                    records.append(parsed)
                }
            }
        }

        // Prune removed/old entries from cache
        cache = cache.filter { seenPaths.contains($0.key) }

        records.sort { $0.modifiedAt > $1.modifiedAt }

        // Aggregate 5h and 7d usage across all recent conversations
        var turns5h = 0, in5h = 0, cache5h = 0, out5h = 0
        var turns7d = 0, in7d = 0, cache7d = 0, out7d = 0
        var active7dCount = 0

        for rec in records {
            var hadTurnIn7d = false
            for t in rec.turns {
                if t.timestamp >= cutoff7d {
                    hadTurnIn7d = true
                    turns7d += 1
                    in7d += t.inputTokens
                    cache7d += t.cacheReadTokens
                    out7d += t.outputTokens
                }
                if t.timestamp >= cutoff5h {
                    turns5h += 1
                    in5h += t.inputTokens
                    cache5h += t.cacheReadTokens
                    out5h += t.outputTokens
                }
            }
            if hadTurnIn7d { active7dCount += 1 }
        }

        let recentContexts = records.prefix(8).map(\.contextSnapshot)
        let activity = LocalActivityTotals(
            turns5h: turns5h,
            inputTokens5h: in5h,
            cacheReadTokens5h: cache5h,
            outputTokens5h: out5h,
            turns7d: turns7d,
            inputTokens7d: in7d,
            cacheReadTokens7d: cache7d,
            outputTokens7d: out7d,
            activeConversations7d: active7dCount
        )

        let cliQuota = parseCLIStatus(home: home)
        let bridgeConfigured = checkCLIBridgeConfigured(home: home)

        return ScanResult(
            recentContexts: recentContexts,
            activity: activity,
            cliQuota: cliQuota,
            bridgeConfigured: bridgeConfigured
        )
    }

    private func parseDate(_ raw: String?) -> Date? {
        guard let raw, !raw.isEmpty else { return nil }
        return isoWithFraction.date(from: raw) ?? isoBasic.date(from: raw)
    }

    private func parseTranscript(
        url: URL,
        conversationID: String,
        source: DataSourceKind,
        modifiedAt: Date,
        fileSize: Int64
    ) -> ParsedTranscriptRecord? {
        guard let data = try? Data(contentsOf: url),
              let content = String(data: data, encoding: .utf8) else {
            return nil
        }

        var firstUserTitle: String?
        var latestModel = ""
        var firstTurnPromptTokens = 0
        var lastTurnTotalTokens = 0
        var turns: [ParsedTranscriptRecord.TurnUsage] = []

        for line in content.split(separator: "\n", omittingEmptySubsequences: true) {
            guard let lineData = line.data(using: .utf8),
                  let obj = try? JSONSerialization.jsonObject(with: lineData) as? [String: Any] else {
                continue
            }

            let type = obj["type"] as? String ?? ""

            if firstUserTitle == nil, type == "USER_INPUT",
               let rawContent = obj["content"] as? String {
                firstUserTitle = extractUserRequestTitle(from: rawContent)
            }

            let inTokens = obj["input_tokens"] as? Int
            let cacheTokens = obj["cache_read_tokens"] as? Int ?? 0
            let outTokens = obj["output_tokens"] as? Int ?? 0

            if let inTokens {
                if let model = obj["model"] as? String, !model.isEmpty {
                    latestModel = model
                }
                let promptTotal = inTokens + cacheTokens
                if firstTurnPromptTokens == 0 {
                    firstTurnPromptTokens = promptTotal
                }
                lastTurnTotalTokens = promptTotal + outTokens

                let ts = parseDate(obj["created_at"] as? String) ?? modifiedAt
                turns.append(.init(
                    timestamp: ts,
                    inputTokens: inTokens,
                    cacheReadTokens: cacheTokens,
                    outputTokens: outTokens
                ))
            }
        }

        guard !turns.isEmpty else { return nil }

        let fallbackTitle = "대화 \(conversationID.prefix(8))"
        return ParsedTranscriptRecord(
            conversationID: conversationID,
            source: source,
            modifiedAt: modifiedAt,
            fileSize: fileSize,
            title: firstUserTitle ?? fallbackTitle,
            latestModelID: latestModel,
            firstTurnPromptTokens: firstTurnPromptTokens,
            lastTurnTotalTokens: lastTurnTotalTokens,
            turnCount: turns.count,
            turns: turns
        )
    }

    private func extractUserRequestTitle(from content: String) -> String? {
        var text = content
        if let start = content.range(of: "<USER_REQUEST>"),
           let end = content.range(of: "</USER_REQUEST>") {
            text = String(content[start.upperBound..<end.lowerBound])
        }
        let cleaned = text
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: "\n", with: " ")
            .replacingOccurrences(of: "  ", with: " ")
        guard !cleaned.isEmpty else { return nil }
        if cleaned.count > 36 {
            return String(cleaned.prefix(35)) + "…"
        }
        return cleaned
    }

    private func parseCLIStatus(home: URL) -> CLIQuotaSnapshot? {
        let statusURL = home
            .appendingPathComponent("Library/Application Support/AntigravityMonitor/cli_status.json")
        guard let attrs = try? FileManager.default.attributesOfItem(atPath: statusURL.path),
              let modDate = attrs[.modificationDate] as? Date,
              let data = try? Data(contentsOf: statusURL),
              let payload = try? JSONDecoder().decode(RawCLIStatusPayload.self, from: data) else {
            return nil
        }

        var grouped: [String: [QuotaBucket]] = [:]
        if let rawQuota = payload.quota {
            for (bucketID, entry) in rawQuota {
                let fraction = entry.remainingFraction ?? 1.0
                let (groupName, label) = parseQuotaBucketName(bucketID)

                // Ignore Unix epoch (1970-01-01) placeholder timestamps for unused buckets
                let parsedReset = parseDate(entry.resetTime)
                let validResetTime: Date?
                if let d = parsedReset, d.timeIntervalSince1970 > 946_684_800 { // > 2000-01-01
                    validResetTime = d
                } else {
                    validResetTime = nil
                }

                let validResetSecs: Double?
                if let s = entry.resetInSeconds, s > 0 {
                    validResetSecs = s
                } else {
                    validResetSecs = nil
                }

                let bucket = QuotaBucket(
                    id: bucketID,
                    groupName: groupName,
                    label: label,
                    remainingFraction: fraction,
                    remainingAmount: entry.remainingAmount,
                    resetTime: validResetTime,
                    initialResetInSeconds: validResetSecs,
                    capturedAt: modDate,
                    isDisabled: entry.disabled ?? false
                )
                grouped[groupName, default: []].append(bucket)
            }
        }

        let quotaGroups: [QuotaGroup] = grouped
            .map { groupName, buckets in
                QuotaGroup(
                    id: groupName,
                    name: groupName,
                    buckets: buckets.sorted {
                        if $0.sortOrder != $1.sortOrder { return $0.sortOrder < $1.sortOrder }
                        return $0.id < $1.id
                    }
                )
            }
            .sorted { lhs, rhs in
                if lhs.name.contains("Gemini") != rhs.name.contains("Gemini") {
                    return lhs.name.contains("Gemini")
                }
                return lhs.name < rhs.name
            }

        var cliContext: ContextWindowSnapshot?
        let hasActiveCLIConversation = !(payload.conversationId ?? "").isEmpty
        if hasActiveCLIConversation, let cw = payload.contextWindow {
            let modelID = payload.model?.id ?? ""
            let modelDisplay = payload.model?.displayName ?? ModelCatalog.displayName(for: modelID)
            let windowSize = (cw.contextWindowSize ?? 0) > 0
                ? (cw.contextWindowSize ?? 512_000)
                : ModelCatalog.defaultContextWindowSize(for: modelID)

            let currentIn = (cw.currentUsage?.inputTokens ?? 0)
                + (cw.currentUsage?.cacheReadInputTokens ?? 0)
                + (cw.currentUsage?.cacheCreationInputTokens ?? 0)
            let currentOut = cw.currentUsage?.outputTokens ?? 0
            let totalUsed: Int
            if currentIn + currentOut > 0 {
                totalUsed = currentIn + currentOut
            } else if let pct = cw.usedPercentage, pct > 0, windowSize > 0 {
                totalUsed = Int((pct / 100.0 * Double(windowSize)).rounded())
            } else {
                totalUsed = (cw.totalInputTokens ?? 0) + (cw.totalOutputTokens ?? 0)
            }

            if totalUsed > 0 {
                let estInstructions = min(totalUsed, 20_700)
                let estConversation = max(0, totalUsed - estInstructions)

                cliContext = ContextWindowSnapshot(
                    conversationID: payload.conversationId ?? "cli-active",
                    title: payload.conversationTitle ?? "Antigravity CLI Session",
                    source: .cli,
                    modelID: modelID,
                    modelDisplayName: modelDisplay,
                    windowSize: windowSize,
                    instructionsAndToolsTokens: estInstructions,
                    conversationTokens: estConversation,
                    totalUsedTokens: totalUsed,
                    updatedAt: modDate,
                    turnCount: 1
                )
            }
        }

        return CLIQuotaSnapshot(
            updatedAt: modDate,
            planTier: payload.planTier,
            email: payload.email,
            agentState: payload.agentState,
            estimatedCostUSD: payload.cost?.totalUsd,
            quotaGroups: quotaGroups,
            contextWindow: cliContext
        )
    }

    private func parseQuotaBucketName(_ bucketID: String) -> (group: String, label: String) {
        let lower = bucketID.lowercased()

        let group: String
        if lower.contains("gemini") {
            group = "Gemini Models"
        } else if lower.hasPrefix("3p") || lower.contains("third") {
            group = "Claude & GPT Models"
        } else if lower.contains("claude") || lower.contains("anthropic") {
            group = "Claude Models"
        } else if lower.contains("gpt") || lower.contains("openai") {
            group = "GPT Models"
        } else if lower.contains("credit") {
            group = "AI Credits"
        } else {
            group = "Model Quota"
        }

        let label: String
        if lower.contains("week") {
            label = "Weekly limit"
        } else if lower.contains("5h") || lower.contains("five") || lower.contains("rolling") {
            label = "5h limit"
        } else if lower.contains("day") || lower.contains("daily") || lower.contains("24h") {
            label = "Daily limit"
        } else if lower.contains("credit") {
            label = "AI Credits"
        } else {
            label = bucketID
                .replacingOccurrences(of: "_", with: " ")
                .replacingOccurrences(of: "-", with: " ")
                .capitalized
        }

        return (group, label)
    }

    private func checkCLIBridgeConfigured(home: URL) -> Bool {
        let settingsURL = home.appendingPathComponent(".gemini/antigravity-cli/settings.json")
        guard let data = try? Data(contentsOf: settingsURL),
              let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let statusLine = obj["statusLine"] as? [String: Any],
              let command = statusLine["command"] as? String else {
            return false
        }
        let enabled = statusLine["enabled"] as? Bool ?? true
        return enabled && command.contains("statusline-bridge.sh")
    }
}

// MARK: - Observable Store (MainActor)

@MainActor
final class UsageStore: ObservableObject {
    @Published private(set) var recentContexts: [ContextWindowSnapshot] = []
    @Published private(set) var activity: LocalActivityTotals = .empty
    @Published private(set) var cliQuota: CLIQuotaSnapshot?
    @Published private(set) var bridgeConfigured: Bool = false
    @Published private(set) var isSyncingQuota: Bool = false
    @Published private(set) var lastRefreshed: Date = Date()
    @Published private(set) var now: Date = Date()
    @Published var selectedConversationID: String?
    @Published var expandedQuotaGroups: Set<String> = []
    @Published var displayMode: MenuBarDisplayMode {
        didSet {
            UserDefaults.standard.set(displayMode.rawValue, forKey: "menuBarDisplayMode")
        }
    }
    @Published var launchAtLogin: Bool = false

    private let scanner = LogScanner()
    private let quotaSyncer = CLIQuotaSyncer()
    private var pollTimer: Timer?
    private var tickTimer: Timer?
    private var quotaSyncTimer: Timer?
    private var lastAutoSyncAt: Date?
    private var lastObservedTranscriptUpdate: Date?
    private let launchAgentLabel = "com.antigravity.monitor"

    init() {
        let saved = UserDefaults.standard.string(forKey: "menuBarDisplayMode") ?? "auto"
        self.displayMode = MenuBarDisplayMode(rawValue: saved) ?? .auto
        self.launchAtLogin = FileManager.default.fileExists(atPath: Self.launchAgentURL().path)

        refreshNow()
        startTimers()
        // Automatically sync server quota once silently at app launch
        syncQuotaInBackground(force: true)
    }

    var activeContext: ContextWindowSnapshot? {
        if let selectedID = selectedConversationID,
           let match = recentContexts.first(where: { $0.conversationID == selectedID }) {
            return match
        }
        if let cliCtx = cliQuota?.contextWindow,
           let latestLocal = recentContexts.first {
            return cliCtx.updatedAt > latestLocal.updatedAt ? cliCtx : latestLocal
        }
        return recentContexts.first ?? cliQuota?.contextWindow
    }

    /// Primary fraction & label displayed in the macOS top menu bar
    var menuBarMetric: (fraction: Double, percentText: String, isQuotaRemaining: Bool) {
        let quotaLabel: () -> (Double, String, Bool)? = {
            guard let quota = self.cliQuota else { return nil }
            let b5h = quota.primary5hBucket
            let bWk = quota.primaryWeeklyBucket

            if let b5h, let bWk {
                let minFraction = min(b5h.remainingFraction, bWk.remainingFraction)
                return (minFraction, "5h \(b5h.remainingPercent)% / wk \(bWk.remainingPercent)%", true)
            } else if let b5h {
                return (b5h.remainingFraction, "5h \(b5h.remainingPercent)%", true)
            } else if let bWk {
                return (bWk.remainingFraction, "wk \(bWk.remainingPercent)%", true)
            } else if let bucket = quota.mostConstrainedBucket {
                return (bucket.remainingFraction, "\(bucket.remainingPercent)%", true)
            }
            return nil
        }

        switch displayMode {
        case .quota:
            if let q = quotaLabel() {
                return q
            }
            if let ctx = activeContext {
                return (ctx.usedFraction, "ctx \(ctx.usedPercent)%", false)
            }
            return (0, "--", false)

        case .context:
            if let ctx = activeContext {
                return (ctx.usedFraction, "ctx \(ctx.usedPercent)%", false)
            }
            return (0, "--", false)

        case .auto:
            // Prefer synced quota if recent (< 6 hours), otherwise show active Context Window %
            if let quota = cliQuota,
               now.timeIntervalSince(quota.updatedAt) < 6 * 3_600,
               let q = quotaLabel() {
                return q
            }
            if let ctx = activeContext {
                return (ctx.usedFraction, "ctx \(ctx.usedPercent)%", false)
            }
            return (0, "--", false)
        }
    }

    func refreshNow() {
        Task {
            let result = await scanner.scan()
            let newestTranscriptDate = result.recentContexts.first?.updatedAt
            let transcriptAdvanced: Bool
            if let newest = newestTranscriptDate, let prev = lastObservedTranscriptUpdate {
                transcriptAdvanced = newest > prev
            } else {
                transcriptAdvanced = false
            }
            if let newest = newestTranscriptDate {
                lastObservedTranscriptUpdate = newest
            }

            self.recentContexts = result.recentContexts
            self.activity = result.activity
            self.cliQuota = result.cliQuota
            self.bridgeConfigured = result.bridgeConfigured
            self.lastRefreshed = Date()
            self.now = Date()

            // When macOS Antigravity App updates a conversation, silently refresh server quota (60s cooldown)
            if transcriptAdvanced {
                self.syncQuotaInBackground(force: false)
            }
        }
    }

    func refreshAndSync() {
        refreshNow()
        syncQuotaInBackground(force: true)
    }

    func syncQuotaInBackground(force: Bool) {
        guard !isSyncingQuota else { return }
        if !force, let last = lastAutoSyncAt, Date().timeIntervalSince(last) < 60 {
            return
        }
        isSyncingQuota = true
        lastAutoSyncAt = Date()
        Task {
            _ = await quotaSyncer.syncOnce()
            let result = await scanner.scan()
            self.recentContexts = result.recentContexts
            self.activity = result.activity
            self.cliQuota = result.cliQuota
            self.bridgeConfigured = result.bridgeConfigured
            self.lastRefreshed = Date()
            self.now = Date()
            self.isSyncingQuota = false
        }
    }

    func toggleLaunchAtLogin(_ enabled: Bool) {
        let plistURL = Self.launchAgentURL()
        let fm = FileManager.default

        if enabled {
            let executablePath = Bundle.main.executablePath ?? ProcessInfo.processInfo.arguments[0]
            let plist: [String: Any] = [
                "Label": launchAgentLabel,
                "ProgramArguments": [executablePath],
                "RunAtLoad": true,
                "KeepAlive": false
            ]
            do {
                try fm.createDirectory(
                    at: plistURL.deletingLastPathComponent(),
                    withIntermediateDirectories: true
                )
                let data = try PropertyListSerialization.data(
                    fromPropertyList: plist,
                    format: .xml,
                    options: 0
                )
                try data.write(to: plistURL, options: .atomic)
                launchAtLogin = true
            } catch {
                launchAtLogin = false
            }
        } else {
            try? fm.removeItem(at: plistURL)
            launchAtLogin = false
        }
    }

    private static func launchAgentURL() -> URL {
        FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Library/LaunchAgents/com.antigravity.monitor.plist")
    }

    private func startTimers() {
        pollTimer = Timer.scheduledTimer(withTimeInterval: 3.0, repeats: true) { [weak self] _ in
            Task { @MainActor in
                self?.refreshNow()
            }
        }
        tickTimer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { [weak self] _ in
            Task { @MainActor in
                self?.now = Date()
            }
        }
        // Periodic silent quota sync every 5 minutes
        quotaSyncTimer = Timer.scheduledTimer(withTimeInterval: 300.0, repeats: true) { [weak self] _ in
            Task { @MainActor in
                self?.syncQuotaInBackground(force: true)
            }
        }
    }
}
