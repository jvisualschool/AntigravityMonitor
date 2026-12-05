import SwiftUI

// MARK: - Circular Ring Gauge (Matches Antigravity Usage UI)

struct QuotaRingGauge: View {
    let fraction: Double
    let isRemainingStyle: Bool
    var size: CGFloat = 21
    var lineWidth: CGFloat = 3.0

    private var clamped: Double {
        min(1.0, max(0.0, fraction))
    }

    private var ringColor: Color {
        if isRemainingStyle {
            if clamped > 0.50 { return Color(red: 0.34, green: 0.69, blue: 0.31) } // Antigravity green
            if clamped > 0.20 { return Color(red: 0.92, green: 0.62, blue: 0.16) } // Amber
            return Color(red: 0.88, green: 0.28, blue: 0.25) // Red
        } else {
            // Context usage: low is green, high is amber/red
            if clamped < 0.65 { return Color(red: 0.34, green: 0.69, blue: 0.31) }
            if clamped < 0.85 { return Color(red: 0.92, green: 0.62, blue: 0.16) }
            return Color(red: 0.88, green: 0.28, blue: 0.25)
        }
    }

    var body: some View {
        ZStack {
            Circle()
                .stroke(Color.primary.opacity(0.14), lineWidth: lineWidth)
            Circle()
                .trim(from: 0, to: clamped)
                .stroke(
                    ringColor,
                    style: StrokeStyle(lineWidth: lineWidth, lineCap: .round)
                )
                .rotationEffect(.degrees(-90))
        }
        .frame(width: size, height: size)
    }
}

// MARK: - Main Popover View (+10% Font Scale + Lucide Icons)

struct PopoverView: View {
    @ObservedObject var store: UsageStore

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            contextWindowSection
                .padding(.horizontal, 18)
                .padding(.top, 16)
                .padding(.bottom, 16)

            Divider()

            usageSection
                .padding(.horizontal, 18)
                .padding(.vertical, 16)

            Divider()

            activitySection
                .padding(.horizontal, 18)
                .padding(.vertical, 13)

            Divider()

            footerSection
                .padding(.horizontal, 16)
                .padding(.vertical, 11)
        }
        .frame(width: 378)
        .background(Color(nsColor: .windowBackgroundColor))
    }

    // MARK: - 1. Context Window Section

    private var contextWindowSection: some View {
        VStack(alignment: .leading, spacing: 11) {
            HStack(alignment: .center, spacing: 6) {
                HStack(spacing: 6) {
                    LucideIcon(name: .layers, size: 15, lineWidth: 1.9)
                        .foregroundStyle(.secondary)
                    Text("Context Window")
                        .font(.system(size: 14.5, weight: .medium))
                        .foregroundStyle(.secondary)
                }

                Spacer()

                if let ctx = store.activeContext {
                    HStack(spacing: 5) {
                        Text(ctx.source.rawValue)
                            .font(.system(size: 11, weight: .semibold))
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(Color.accentColor.opacity(0.14))
                            .foregroundStyle(Color.accentColor)
                            .clipShape(RoundedRectangle(cornerRadius: 4))

                        LucideIcon(name: .sparkles, size: 12, lineWidth: 1.8)
                            .foregroundStyle(.secondary)

                        Text(ctx.modelDisplayName)
                            .font(.system(size: 12, weight: .medium))
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }
                }
            }

            if let ctx = store.activeContext {
                HStack(alignment: .firstTextBaseline) {
                    Text("\(ctx.usedPercent)% used")
                        .font(.system(size: 16.5, weight: .semibold))
                        .monospacedDigit()
                        .foregroundStyle(.primary)

                    Spacer()

                    Text("\(TokenFormatter.short(ctx.totalUsedTokens)) of \(TokenFormatter.short(ctx.windowSize)) tokens")
                        .font(.system(size: 14.5))
                        .monospacedDigit()
                        .foregroundStyle(.secondary)
                }

                // Segmented Progress Bar (Instructions + Conversation + Free)
                GeometryReader { geo in
                    let totalW = geo.size.width
                    let instW = max(ctx.instructionsFraction > 0 ? 4 : 0, totalW * ctx.instructionsFraction)
                    let convW = max(0, min(totalW - instW, totalW * ctx.conversationFraction))

                    ZStack(alignment: .leading) {
                        Capsule()
                            .fill(Color.primary.opacity(0.10))

                        HStack(spacing: 0) {
                            Rectangle()
                                .fill(Color.primary.opacity(0.55))
                                .frame(width: instW)
                            Rectangle()
                                .fill(Color.primary.opacity(0.32))
                                .frame(width: convW)
                        }
                        .clipShape(Capsule())
                    }
                }
                .frame(height: 8)

                // Breakdown Rows
                VStack(spacing: 7) {
                    breakdownRow(
                        dotColor: Color.primary.opacity(0.55),
                        isOutline: false,
                        title: "Instructions and tools",
                        value: TokenFormatter.short(ctx.instructionsAndToolsTokens)
                    )
                    breakdownRow(
                        dotColor: Color.primary.opacity(0.32),
                        isOutline: false,
                        title: "Conversation",
                        value: TokenFormatter.short(ctx.conversationTokens)
                    )
                    breakdownRow(
                        dotColor: Color.primary.opacity(0.25),
                        isOutline: true,
                        title: "Free",
                        value: TokenFormatter.short(ctx.freeTokens)
                    )
                }
                .padding(.top, 2)

                // Conversation Switcher when multiple recent chats exist
                if store.recentContexts.count > 1 {
                    HStack(spacing: 6) {
                        Menu {
                            Button("자동 (가장 최근 대화)") {
                                store.selectedConversationID = nil
                            }
                            Divider()
                            ForEach(store.recentContexts, id: \.conversationID) { item in
                                Button {
                                    store.selectedConversationID = item.conversationID
                                } label: {
                                    Text("\(item.title) (\(item.usedPercent)%)")
                                }
                            }
                        } label: {
                            HStack(spacing: 5) {
                                LucideIcon(name: .messageSquare, size: 12, lineWidth: 1.8)
                                Text(ctx.title)
                                    .lineLimit(1)
                                    .truncationMode(.tail)
                                LucideIcon(name: .chevronsUpDown, size: 11, lineWidth: 1.8)
                            }
                            .font(.system(size: 12))
                            .foregroundStyle(.secondary)
                        }
                        .menuStyle(.borderlessButton)
                        .fixedSize(horizontal: false, vertical: true)

                        Spacer()

                        Text(TokenFormatter.relativeTime(from: ctx.updatedAt, now: store.now))
                            .font(.system(size: 11.5))
                            .foregroundStyle(.tertiary)
                    }
                    .padding(.top, 3)
                }
            } else {
                Text("최근 7일 내 활성 Antigravity 대화가 없습니다.")
                    .font(.system(size: 14))
                    .foregroundStyle(.secondary)
                    .padding(.vertical, 6)
            }
        }
    }

    private func breakdownRow(dotColor: Color, isOutline: Bool, title: String, value: String) -> some View {
        HStack(spacing: 9) {
            if isOutline {
                Circle()
                    .strokeBorder(dotColor, lineWidth: 1.3)
                    .background(Circle().fill(Color.primary.opacity(0.05)))
                    .frame(width: 9, height: 9)
            } else {
                Circle()
                    .fill(dotColor)
                    .frame(width: 9, height: 9)
            }

            Text(title)
                .font(.system(size: 14.5))
                .foregroundStyle(.primary)

            Spacer()

            Text(value)
                .font(.system(size: 14.5, weight: .medium))
                .monospacedDigit()
                .foregroundStyle(.primary)
        }
    }

    // MARK: - 2. Usage / Quota Section

    private var usageSection: some View {
        VStack(alignment: .leading, spacing: 11) {
            HStack {
                HStack(spacing: 6) {
                    LucideIcon(name: .gauge, size: 15, lineWidth: 1.9)
                        .foregroundStyle(.secondary)
                    Text("Usage")
                        .font(.system(size: 14.5, weight: .medium))
                        .foregroundStyle(.secondary)
                }

                Spacer()

                if store.isSyncingQuota {
                    HStack(spacing: 5) {
                        ProgressView()
                            .controlSize(.mini)
                        Text("쿼터 동기화 중…")
                            .font(.system(size: 11.5))
                            .foregroundStyle(.secondary)
                    }
                } else if let quota = store.cliQuota {
                    HStack(spacing: 5) {
                        if let tier = quota.planTier, !tier.isEmpty {
                            Text(tier)
                                .font(.system(size: 11, weight: .semibold))
                                .padding(.horizontal, 6.5)
                                .padding(.vertical, 2)
                                .background(Color.green.opacity(0.15))
                                .foregroundStyle(Color(red: 0.25, green: 0.62, blue: 0.24))
                                .clipShape(Capsule())
                        }
                        Text("동기화 \(TokenFormatter.relativeTime(from: quota.updatedAt, now: store.now))")
                            .font(.system(size: 11.5))
                            .foregroundStyle(.tertiary)
                    }
                } else {
                    Text(store.bridgeConfigured ? "자동 동기화 준비 중" : "CLI 브리지 미연결")
                        .font(.system(size: 11.5))
                        .foregroundStyle(.tertiary)
                }
            }

            if let quota = store.cliQuota, !quota.quotaGroups.isEmpty {
                VStack(alignment: .leading, spacing: 12) {
                    ForEach(quota.quotaGroups) { group in
                        let isCollapsible = !group.name.contains("Gemini")
                        let isExpanded = !isCollapsible || store.expandedQuotaGroups.contains(group.id)

                        VStack(alignment: .leading, spacing: 9) {
                            if isCollapsible {
                                Button {
                                    withAnimation(.easeInOut(duration: 0.18)) {
                                        if store.expandedQuotaGroups.contains(group.id) {
                                            store.expandedQuotaGroups.remove(group.id)
                                        } else {
                                            store.expandedQuotaGroups.insert(group.id)
                                        }
                                    }
                                } label: {
                                    HStack(spacing: 6) {
                                        LucideIcon(
                                            name: isExpanded ? .chevronDown : .chevronRight,
                                            size: 14,
                                            lineWidth: 2.0
                                        )
                                        .foregroundStyle(.secondary)

                                        Text(group.name)
                                            .font(.system(size: 14.5, weight: .semibold))
                                            .foregroundStyle(.primary)

                                        Spacer()

                                        if !isExpanded,
                                           let minBucket = group.buckets.filter({ !$0.isDisabled }).min(by: { $0.remainingFraction < $1.remainingFraction }) {
                                            Text("\(minBucket.remainingPercent)% left")
                                                .font(.system(size: 13))
                                                .monospacedDigit()
                                                .foregroundStyle(.secondary)
                                            QuotaRingGauge(
                                                fraction: minBucket.remainingFraction,
                                                isRemainingStyle: true,
                                                size: 16,
                                                lineWidth: 2.4
                                            )
                                        }
                                    }
                                    .padding(.vertical, 4)
                                    .padding(.horizontal, 6)
                                    .background(Color.primary.opacity(0.035))
                                    .clipShape(RoundedRectangle(cornerRadius: 6))
                                    .contentShape(Rectangle())
                                }
                                .buttonStyle(.plain)
                            } else {
                                Text(group.name)
                                    .font(.system(size: 15.5, weight: .semibold))
                                    .foregroundStyle(.primary)
                            }

                            if isExpanded {
                                HStack(spacing: 10) {
                                    ForEach(group.buckets) { bucket in
                                        quotaGaugeCard(bucket: bucket)
                                    }
                                }
                            }
                        }
                    }

                    if let email = quota.email, !email.isEmpty {
                        HStack {
                            Text(email)
                                .font(.system(size: 12))
                                .foregroundStyle(.tertiary)
                                .lineLimit(1)
                            Spacer()
                            if let usd = quota.estimatedCostUSD, usd > 0 {
                                Text(String(format: "Est. $%.2f", usd))
                                    .font(.system(size: 12))
                                    .monospacedDigit()
                                    .foregroundStyle(.tertiary)
                            }
                        }
                        .padding(.top, 2)
                    }
                }
            } else {
                // Clean guidance card while waiting for first background CLI sync
                VStack(alignment: .leading, spacing: 9) {
                    Text("Gemini Models · Weekly / 5h Quota")
                        .font(.system(size: 14.5, weight: .semibold))
                        .foregroundStyle(.primary)

                    Text(store.isSyncingQuota
                         ? "백그라운드에서 공식 Antigravity CLI를 통해 서버 잔여 쿼터를 불러오는 중입니다 (약 4초 소요)…"
                         : "앱 실행 시 백그라운드에서 자동으로 서버 쿼터를 동기화합니다. 아래 버튼으로 즉시 갱신할 수도 있습니다.")
                        .font(.system(size: 12.5))
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)

                    Button {
                        store.refreshAndSync()
                    } label: {
                        HStack(spacing: 6) {
                            LucideIcon(name: .refreshCw, size: 13.5, lineWidth: 1.9)
                            Text(store.isSyncingQuota ? "동기화 중…" : "지금 서버 쿼터 동기화")
                        }
                        .font(.system(size: 12.5, weight: .medium))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 6)
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.regular)
                    .disabled(store.isSyncingQuota)
                }
                .padding(11)
                .background(Color.primary.opacity(0.04))
                .clipShape(RoundedRectangle(cornerRadius: 9))
            }
        }
    }

    private func quotaGaugeCard(bucket: QuotaBucket) -> some View {
        VStack(spacing: 9) {
            ZStack {
                QuotaRingGauge(
                    fraction: bucket.isDisabled ? 0 : bucket.remainingFraction,
                    isRemainingStyle: true,
                    size: 52,
                    lineWidth: 5.2
                )
                Text(bucket.isDisabled ? "--" : "\(bucket.remainingPercent)%")
                    .font(.system(size: 14, weight: .bold))
                    .monospacedDigit()
                    .foregroundStyle(bucket.isDisabled ? .tertiary : .primary)
            }

            VStack(spacing: 2.5) {
                Text(bucket.label)
                    .font(.system(size: 13.5, weight: .semibold))
                    .foregroundStyle(.primary)
                    .lineLimit(1)

                if bucket.isDisabled {
                    Text("Disabled")
                        .font(.system(size: 12))
                        .foregroundStyle(.tertiary)
                } else if let secs = bucket.remainingSeconds(at: store.now) {
                    Text("Resets in \(TokenFormatter.duration(secs))")
                        .font(.system(size: 12))
                        .monospacedDigit()
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                } else if bucket.remainingPercent >= 100 {
                    Text("Ready · Full")
                        .font(.system(size: 12))
                        .foregroundStyle(.tertiary)
                }
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 12)
        .padding(.horizontal, 8)
        .background(Color.primary.opacity(0.035))
        .clipShape(RoundedRectangle(cornerRadius: 10))
    }

    // MARK: - 3. Local Activity Summary (5h / 7d from transcript.jsonl)

    private var activitySection: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                HStack(spacing: 6) {
                    LucideIcon(name: .activity, size: 13.5, lineWidth: 1.9)
                        .foregroundStyle(.secondary)
                    Text("Local Token Activity")
                        .font(.system(size: 12.5, weight: .medium))
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Text("최근 7일 대화 \(store.activity.activeConversations7d)개")
                    .font(.system(size: 11.5))
                    .foregroundStyle(.tertiary)
            }

            HStack(spacing: 9) {
                activityCard(
                    icon: .clock,
                    title: "최근 5시간",
                    primaryValue: TokenFormatter.short(store.activity.totalTokens5h),
                    detail: "\(store.activity.turns5h)턴 · 신규 \(TokenFormatter.short(store.activity.freshTokens5h))"
                )
                activityCard(
                    icon: .calendar,
                    title: "최근 7일",
                    primaryValue: TokenFormatter.short(store.activity.totalTokens7d),
                    detail: "\(store.activity.turns7d)턴 · 신규 \(TokenFormatter.short(store.activity.freshTokens7d))"
                )
            }
        }
    }

    private func activityCard(icon: LucideIconName, title: String, primaryValue: String, detail: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 5) {
                LucideIcon(name: icon, size: 12, lineWidth: 1.85)
                    .foregroundStyle(.secondary)
                Text(title)
                    .font(.system(size: 11.5))
                    .foregroundStyle(.secondary)
            }
            Text(primaryValue)
                .font(.system(size: 15.5, weight: .semibold))
                .monospacedDigit()
                .foregroundStyle(.primary)
            Text(detail)
                .font(.system(size: 11))
                .foregroundStyle(.tertiary)
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
        .background(Color.primary.opacity(0.04))
        .clipShape(RoundedRectangle(cornerRadius: 8))
    }

    // MARK: - 4. Footer Controls

    private var footerSection: some View {
        HStack(spacing: 10) {
            Picker("", selection: $store.displayMode) {
                ForEach(MenuBarDisplayMode.allCases) { mode in
                    Text(mode.title).tag(mode)
                }
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            .controlSize(.small)
            .frame(width: 174)
            .help("메뉴바에 표시할 지표 선택")

            Spacer()

            Button {
                store.toggleLaunchAtLogin(!store.launchAtLogin)
            } label: {
                LucideIcon(name: .zap, size: 14.5, lineWidth: 1.9, filled: store.launchAtLogin)
                    .foregroundStyle(store.launchAtLogin ? Color.accentColor : Color.secondary)
            }
            .buttonStyle(.plain)
            .help(store.launchAtLogin ? "로그인 시 자동 실행: 켜짐" : "로그인 시 자동 실행: 꺼짐")

            Button {
                store.refreshAndSync()
            } label: {
                LucideIcon(name: .refreshCw, size: 14, lineWidth: 1.9)
                    .foregroundStyle(store.isSyncingQuota ? Color.accentColor : Color.secondary)
                    .rotationEffect(.degrees(store.isSyncingQuota ? 360 : 0))
                    .animation(
                        store.isSyncingQuota
                            ? .linear(duration: 1.0).repeatForever(autoreverses: false)
                            : .default,
                        value: store.isSyncingQuota
                    )
            }
            .buttonStyle(.plain)
            .disabled(store.isSyncingQuota)
            .help("로컬 로그 및 서버 쿼터 지금 동기화")

            Button {
                NSApplication.shared.terminate(nil)
            } label: {
                LucideIcon(name: .power, size: 14, lineWidth: 1.9)
                    .foregroundStyle(.secondary)
            }
            .buttonStyle(.plain)
            .help("Antigravity Monitor 종료")
        }
    }
}
