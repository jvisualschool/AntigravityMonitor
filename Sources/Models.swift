import Foundation

// MARK: - Formatting Helpers

enum TokenFormatter {
    static func short(_ count: Int) -> String {
        let absCount = abs(count)
        let sign = count < 0 ? "-" : ""
        if absCount >= 1_000_000 {
            let val = Double(absCount) / 1_000_000.0
            return String(format: "%@%.1fM", sign, val).replacingOccurrences(of: ".0M", with: "M")
        } else if absCount >= 1_000 {
            let val = Double(absCount) / 1_000.0
            if val >= 100 {
                return String(format: "%@%.0fK", sign, val)
            }
            return String(format: "%@%.1fK", sign, val).replacingOccurrences(of: ".0K", with: "K")
        }
        return "\(count)"
    }

    static func duration(_ seconds: TimeInterval) -> String {
        let total = max(0, Int(seconds.rounded()))
        if total == 0 { return "now" }
        let days = total / 86_400
        let hours = (total % 86_400) / 3_600
        let mins = (total % 3_600) / 60
        if days > 0 {
            return hours > 0 ? "\(days)d \(hours)h" : "\(days)d"
        } else if hours > 0 {
            return mins > 0 ? "\(hours)h \(mins)m" : "\(hours)h"
        } else if mins > 0 {
            return "\(mins)m"
        } else {
            return "\(total)s"
        }
    }

    static func relativeTime(from date: Date, now: Date) -> String {
        let diff = max(0, Int(now.timeIntervalSince(date)))
        if diff < 10 { return "방금 전" }
        if diff < 60 { return "\(diff)초 전" }
        if diff < 3_600 { return "\(diff / 60)분 전" }
        if diff < 86_400 { return "\(diff / 3_600)시간 전" }
        return "\(diff / 86_400)일 전"
    }
}

// MARK: - Model Catalog & Context Window Sizes

enum ModelCatalog {
    static func displayName(for rawID: String) -> String {
        let lower = rawID.lowercased()
        if lower.isEmpty { return "Unknown Model" }

        // Already human-readable (e.g. "Gemini 4 Neon (High)")
        if rawID.contains(" ") { return rawID }

        let parts = rawID.split(separator: "-").map(String.init)
        guard !parts.isEmpty else { return rawID }

        let effortTokens: Set<String> = ["low", "medium", "high", "xhigh", "max"]
        var effort: String?
        var coreParts: [String] = []

        for part in parts {
            let p = part.lowercased()
            if p == "tiered" { continue }
            if effortTokens.contains(p) {
                effort = p == "xhigh" ? "XHigh" : p.capitalized
            } else {
                coreParts.append(part.capitalized)
            }
        }

        // Merge version numbers like ["Claude", "Opus", "5", "5"] -> "Claude Opus 5.5"
        var merged: [String] = []
        var i = 0
        while i < coreParts.count {
            if i + 1 < coreParts.count,
               Int(coreParts[i]) != nil,
               Int(coreParts[i + 1]) != nil {
                merged.append("\(coreParts[i]).\(coreParts[i + 1])")
                i += 2
            } else {
                merged.append(coreParts[i])
                i += 1
            }
        }

        let base = merged.joined(separator: " ")
        if let effort {
            return "\(base) (\(effort))"
        }
        return base
    }

    static func defaultContextWindowSize(for modelID: String) -> Int {
        let lower = modelID.lowercased()
        if lower.contains("claude") {
            return 200_000
        }
        if lower.contains("gpt") || lower.contains("o3") || lower.contains("o4") {
            return 200_000
        }
        // Gemini 4 Neon / Hydrogen / Carbon / Argon default 512K in Antigravity UI
        return 512_000
    }
}

// MARK: - App Domain Models

enum DataSourceKind: String, Codable, Sendable {
    case app = "App"
    case cli = "CLI"
    case ide = "IDE"
}

enum MenuBarDisplayMode: String, CaseIterable, Identifiable, Codable {
    case auto = "auto"
    case context = "context"
    case quota = "quota"

    var id: String { rawValue }

    var title: String {
        switch self {
        case .auto: return "자동"
        case .context: return "컨텍스트"
        case .quota: return "쿼터"
        }
    }
}

struct ContextWindowSnapshot: Equatable, Sendable {
    let conversationID: String
    let title: String
    let source: DataSourceKind
    let modelID: String
    let modelDisplayName: String
    let windowSize: Int
    let instructionsAndToolsTokens: Int
    let conversationTokens: Int
    let totalUsedTokens: Int
    let updatedAt: Date
    let turnCount: Int

    var freeTokens: Int {
        max(0, windowSize - totalUsedTokens)
    }

    var usedFraction: Double {
        guard windowSize > 0 else { return 0 }
        return min(1.0, max(0.0, Double(totalUsedTokens) / Double(windowSize)))
    }

    var usedPercent: Int {
        Int((usedFraction * 100.0).rounded())
    }

    var instructionsFraction: Double {
        guard windowSize > 0 else { return 0 }
        return min(1.0, max(0.0, Double(instructionsAndToolsTokens) / Double(windowSize)))
    }

    var conversationFraction: Double {
        guard windowSize > 0 else { return 0 }
        let maxRemaining = max(0.0, 1.0 - instructionsFraction)
        return min(maxRemaining, max(0.0, Double(conversationTokens) / Double(windowSize)))
    }
}

struct QuotaBucket: Identifiable, Equatable, Sendable {
    let id: String
    let groupName: String
    let label: String
    let remainingFraction: Double
    let remainingAmount: Double?
    let resetTime: Date?
    let initialResetInSeconds: Double?
    let capturedAt: Date
    let isDisabled: Bool

    var sortOrder: Int {
        let lower = id.lowercased()
        if lower.contains("5h") || lower.contains("hour") || lower.contains("rolling") { return 0 }
        if lower.contains("week") { return 1 }
        return 2
    }

    func remainingSeconds(at now: Date) -> TimeInterval? {
        if let resetTime {
            return max(0, resetTime.timeIntervalSince(now))
        }
        if let initialResetInSeconds {
            let elapsed = now.timeIntervalSince(capturedAt)
            return max(0, initialResetInSeconds - elapsed)
        }
        return nil
    }

    var remainingPercent: Int {
        Int((min(1.0, max(0.0, remainingFraction)) * 100.0).rounded())
    }
}

struct QuotaGroup: Identifiable, Equatable, Sendable {
    let id: String
    let name: String
    let buckets: [QuotaBucket]
}

struct LocalActivityTotals: Equatable, Sendable {
    let turns5h: Int
    let inputTokens5h: Int
    let cacheReadTokens5h: Int
    let outputTokens5h: Int
    let turns7d: Int
    let inputTokens7d: Int
    let cacheReadTokens7d: Int
    let outputTokens7d: Int
    let activeConversations7d: Int

    var totalTokens5h: Int { inputTokens5h + cacheReadTokens5h + outputTokens5h }
    var freshTokens5h: Int { inputTokens5h + outputTokens5h }
    var totalTokens7d: Int { inputTokens7d + cacheReadTokens7d + outputTokens7d }
    var freshTokens7d: Int { inputTokens7d + outputTokens7d }

    static let empty = LocalActivityTotals(
        turns5h: 0, inputTokens5h: 0, cacheReadTokens5h: 0, outputTokens5h: 0,
        turns7d: 0, inputTokens7d: 0, cacheReadTokens7d: 0, outputTokens7d: 0,
        activeConversations7d: 0
    )
}

struct CLIQuotaSnapshot: Equatable, Sendable {
    let updatedAt: Date
    let planTier: String?
    let email: String?
    let agentState: String?
    let estimatedCostUSD: Double?
    let quotaGroups: [QuotaGroup]
    let contextWindow: ContextWindowSnapshot?

    var mostConstrainedBucket: QuotaBucket? {
        let active = quotaGroups.flatMap(\.buckets).filter { !$0.isDisabled }
        return active.min(by: { $0.remainingFraction < $1.remainingFraction })
    }

    var primary5hBucket: QuotaBucket? {
        let all = quotaGroups.flatMap(\.buckets).filter { !$0.isDisabled }
        return all.first(where: { $0.id.lowercased().contains("gemini") && ($0.id.lowercased().contains("5h") || $0.label.lowercased().contains("5h")) })
            ?? all.first(where: { $0.id.lowercased().contains("5h") || $0.label.lowercased().contains("5h") })
    }

    var primaryWeeklyBucket: QuotaBucket? {
        let all = quotaGroups.flatMap(\.buckets).filter { !$0.isDisabled }
        return all.first(where: { $0.id.lowercased().contains("gemini") && ($0.id.lowercased().contains("week") || $0.label.lowercased().contains("week")) })
            ?? all.first(where: { $0.id.lowercased().contains("week") || $0.label.lowercased().contains("week") })
    }
}

// MARK: - Raw CLI statusLine JSON Payload (Official Schema)

struct RawCLIStatusPayload: Decodable {
    let conversationId: String?
    let conversationTitle: String?
    let model: RawModel?
    let contextWindow: RawContextWindow?
    let quota: [String: RawQuotaEntry]?
    let agentState: String?
    let planTier: String?
    let email: String?
    let cost: RawCost?

    enum CodingKeys: String, CodingKey {
        case conversationId = "conversation_id"
        case conversationTitle = "conversation_title"
        case model
        case contextWindow = "context_window"
        case quota
        case agentState = "agent_state"
        case planTier = "plan_tier"
        case email
        case cost
    }

    struct RawModel: Decodable {
        let id: String?
        let displayName: String?
        let effort: String?

        enum CodingKeys: String, CodingKey {
            case id
            case displayName = "display_name"
            case effort
        }
    }

    struct RawContextWindow: Decodable {
        let totalInputTokens: Int?
        let totalOutputTokens: Int?
        let contextWindowSize: Int?
        let usedPercentage: Double?
        let remainingPercentage: Double?
        let currentUsage: RawCurrentUsage?

        enum CodingKeys: String, CodingKey {
            case totalInputTokens = "total_input_tokens"
            case totalOutputTokens = "total_output_tokens"
            case contextWindowSize = "context_window_size"
            case usedPercentage = "used_percentage"
            case remainingPercentage = "remaining_percentage"
            case currentUsage = "current_usage"
        }

        struct RawCurrentUsage: Decodable {
            let inputTokens: Int?
            let outputTokens: Int?
            let cacheCreationInputTokens: Int?
            let cacheReadInputTokens: Int?

            enum CodingKeys: String, CodingKey {
                case inputTokens = "input_tokens"
                case outputTokens = "output_tokens"
                case cacheCreationInputTokens = "cache_creation_input_tokens"
                case cacheReadInputTokens = "cache_read_input_tokens"
            }
        }
    }

    struct RawQuotaEntry: Decodable {
        let remainingFraction: Double?
        let remainingAmount: Double?
        let resetTime: String?
        let resetInSeconds: Double?
        let disabled: Bool?

        enum CodingKeys: String, CodingKey {
            case remainingFraction = "remaining_fraction"
            case remainingAmount = "remaining_amount"
            case resetTime = "reset_time"
            case resetInSeconds = "reset_in_seconds"
            case disabled
        }
    }

    struct RawCost: Decodable {
        let totalUsd: Double?
        let subagentUsd: Double?
        let estimated: Bool?

        enum CodingKeys: String, CodingKey {
            case totalUsd = "total_usd"
            case subagentUsd = "subagent_usd"
            case estimated
        }
    }
}
