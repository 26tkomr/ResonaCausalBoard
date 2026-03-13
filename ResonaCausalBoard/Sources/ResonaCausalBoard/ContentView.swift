import SwiftUI

private struct ThemeCompanyMarketLink {
    let theme: ThemeKind
    let companies: [String]
    let markets: [MarketKind]
}

struct ContentView: View {
    @Environment(\.scenePhase) private var scenePhase
    @StateObject private var viewModel = BoardViewModel()
    @State private var activePage = 0
    @State private var selectedMacroRegion: MacroRegion = .unitedStates
    @State private var selectedTheme: ThemeKind? = nil
    @State private var selectedMarket: MarketKind?
    @State private var showFlowLegend = false
    @State private var highlightedChain: HighlightedChain? = nil
    @State private var showOnboarding = false
    @State private var showHelpCenter = false
    @State private var helpTopic: HelpTopic?
    @AppStorage("hasSeenOnboarding") private var hasSeenOnboarding = false
    @AppStorage("hasSeenThemeTooltip") private var hasSeenThemeTooltip = false
    @AppStorage("hasSeenMarketTooltip") private var hasSeenMarketTooltip = false
    @AppStorage("hasSeenTimelineTooltip") private var hasSeenTimelineTooltip = false
    @AppStorage("isMacroIntelligenceUnlocked") private var isMacroIntelligenceUnlocked = false

    var body: some View {
        ZStack(alignment: .bottomTrailing) {
            TabView(selection: $activePage) {
                dashboardPage
                    .tag(0)
                worldImpactMapPage
                    .tag(1)
                intelligencePage
                    .tag(2)
            }
            .tabViewStyle(.page(indexDisplayMode: .never))

            pageIndicator
        }
        .coordinateSpace(name: "board")
        .onAppear {
            viewModel.bootstrap()
            refreshHighlightedChain(animated: false)
            if !hasSeenOnboarding {
                showOnboarding = true
            }
        }
        .onDisappear {
            viewModel.teardown()
        }
        .onChange(of: scenePhase) { _, newPhase in
            if newPhase == .active {
                viewModel.refreshMarketsOnForeground()
            }
        }
        .onChange(of: selectedTheme) { _, newValue in
            let filtered = filteredRelatedNews
            print("[NEWS] selectedTheme=\(String(describing: newValue)) headlines=\(filtered.map { $0.title })")
            refreshHighlightedChain()
        }
        .onChange(of: viewModel.strongestChain) { _, _ in
            refreshHighlightedChain()
        }
        .onChange(of: viewModel.marketUpdatedAt) { _, _ in
            refreshHighlightedChain()
        }
        .sheet(item: $selectedMarket) { market in
            MarketInfoSheet(
                market: market,
                snapshot: marketSnapshot(for: market),
                primaryDriver: primaryDriver(for: market)
            )
                .presentationDetents([.medium, .large])
                .presentationDragIndicator(.visible)
        }
        .sheet(item: $helpTopic) { topic in
            SectionInfoSheet(topic: topic)
                .presentationDetents([.fraction(0.34), .medium])
                .presentationDragIndicator(.visible)
        }
        .sheet(isPresented: $showHelpCenter) {
            HelpCenterView {
                hasSeenOnboarding = false
                showOnboarding = true
            }
            .presentationDetents([.medium, .large])
            .presentationDragIndicator(.visible)
        }
        .fullScreenCover(isPresented: $showOnboarding) {
            OnboardingFlowView(
                onSkip: {
                    hasSeenOnboarding = true
                    showOnboarding = false
                },
                onFinish: {
                    hasSeenOnboarding = true
                    showOnboarding = false
                }
            )
        }
    }

    private var dashboardPage: some View {
        GeometryReader { geo in
            let spacing: CGFloat = 12
            let padding: CGFloat = 12
            let screenHeight = max(640, geo.size.height)
            let headerMinHeight = max(150, screenHeight * 0.20)
            let newsHeroMinHeight = max(92, screenHeight * 0.11)
            let themeMinHeight = max(280, screenHeight * 0.45)
            let companyMinHeight = max(120, screenHeight * 0.15)
            let relatedNewsMinHeight = max(150, screenHeight * 0.18)
            let marketMinHeight = max(344, screenHeight * 0.10)
            let timelineMinHeight = max(150, screenHeight * 0.10)

            ZStack {
                backgroundLayer
                ScrollView(.vertical, showsIndicators: false) {
                    VStack(spacing: spacing) {
                        worldSnapshotPanel
                            .frame(minHeight: 84, alignment: .top)

                        worldStatusPanel
                            .frame(minHeight: 86, alignment: .top)

                        dailySignalPanel
                            .frame(minHeight: 86, alignment: .top)

                        todayInsightPanel
                            .frame(minHeight: 96, alignment: .top)

                        dashboardHeader
                            .frame(minHeight: headerMinHeight, alignment: .top)

                        strongestNewsPanel
                            .frame(minHeight: newsHeroMinHeight, alignment: .top)

                        topLayer(fieldHeight: max(250, themeMinHeight - 12))
                            .frame(minHeight: themeMinHeight, alignment: .top)

                        causalInsightPanel

                        companyLayer
                            .frame(minHeight: companyMinHeight, alignment: .top)

                        bottomLayer(height: marketMinHeight)
                            .frame(minHeight: marketMinHeight, alignment: .top)

                        timelineLayer
                            .frame(minHeight: timelineMinHeight, alignment: .top)

                        relatedNewsPanel
                            .frame(minHeight: relatedNewsMinHeight, alignment: .top)
                    }
                    .padding(padding)
                }
            }
        }
    }

    private var worldImpactMapPage: some View {
        ZStack {
            backgroundLayer
            InternationalMacroView(
                snapshot: viewModel.macroSnapshot(for: selectedMacroRegion, selectedTheme: selectedTheme),
                selectedRegion: $selectedMacroRegion
            )
            .padding(.horizontal, 16)
            .padding(.bottom, 24)
        }
    }

    private var pageIndicator: some View {
        HStack(spacing: 10) {
            pageDot(index: 0)
            pageDot(index: 1)
            pageDot(index: 2)
            Text(pageTitle(for: activePage))
                .font(.system(size: 10, weight: .semibold, design: .rounded))
                .foregroundStyle(Color.white.opacity(0.72))
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
        .background(
            Capsule(style: .continuous)
                .fill(Color.black.opacity(0.28))
                .overlay(
                    Capsule(style: .continuous)
                        .stroke(Color.white.opacity(0.18), lineWidth: 0.8)
                )
        )
        .padding(.bottom, 10)
        .padding(.trailing, 12)
    }

    private func pageDot(index: Int) -> some View {
        Circle()
            .fill(Color.white.opacity(activePage == index ? 0.90 : 0.34))
            .frame(width: activePage == index ? 8 : 6, height: activePage == index ? 8 : 6)
            .animation(.easeInOut(duration: 0.2), value: activePage)
    }

    private func pageTitle(for page: Int) -> String {
        switch page {
        case 0: return "Dashboard"
        case 1: return "Macro"
        case 2: return "Intelligence"
        default: return "Dashboard"
        }
    }

    private var intelligencePage: some View {
        ZStack {
            backgroundLayer
            MacroIntelligenceView(
                isUnlocked: isMacroIntelligenceUnlocked,
                forecast: causalForecastSnapshot,
                capitalFlow: capitalFlowSnapshot,
                shockRadar: shockRadarSnapshot,
                premiumInsights: premiumInsightsForDisplay,
                onUnlock: { isMacroIntelligenceUnlocked = true },
                onSelectTheme: { theme in
                    selectedTheme = theme
                    activePage = 0
                }
            )
            .padding(.horizontal, 16)
            .padding(.bottom, 24)
        }
    }

    private var backgroundLayer: some View {
        LinearGradient(
            colors: [
                Color(red: 0.03, green: 0.05, blue: 0.09),
                Color(red: 0.02, green: 0.03, blue: 0.06)
            ],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
        .overlay(
            RadialGradient(
                colors: [Color(red: 0.10, green: 0.16, blue: 0.30).opacity(0.44), .clear],
                center: .topLeading,
                startRadius: 40,
                endRadius: 780
            )
        )
        .ignoresSafeArea()
    }

    private var header: some View {
        VStack(alignment: .center, spacing: 8) {
            headerTitleRow
            headerStatusRow
        }
    }

    private var dashboardHeader: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Spacer()
                VStack(spacing: 2) {
                    Text("ResonaCausalBoard")
                        .font(.system(size: 18, weight: .bold, design: .rounded))
                        .foregroundStyle(Color.white.opacity(0.96))
                    Text("Causal Pressure Board")
                        .font(.system(size: 10, weight: .medium, design: .rounded))
                        .foregroundStyle(Color.white.opacity(0.60))
                }
                Spacer()
                Button {
                    showHelpCenter = true
                } label: {
                    Image(systemName: "questionmark.circle")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(Color.white.opacity(0.78))
                }
                .buttonStyle(.plain)
                liveBadge
            }
            HStack(alignment: .top, spacing: 10) {
                VStack(alignment: .leading, spacing: 6) {
                    infoHeading("GLOBAL TENSION", topic: .globalTension)
                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        Text("\(viewModel.globalTension.scorePercent)")
                            .font(.system(size: 27, weight: .bold, design: .rounded))
                            .foregroundStyle(tensionColor(for: viewModel.globalTension.level))
                        Text(viewModel.globalTension.level.label)
                            .font(.system(size: 13, weight: .semibold, design: .rounded))
                            .foregroundStyle(Color.white.opacity(0.86))
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)

                Button {
                    if let theme = viewModel.globalDriver?.theme {
                        handleGlobalDriverTap(theme: theme)
                    }
                } label: {
                    VStack(alignment: .leading, spacing: 6) {
                        infoHeading("GLOBAL DRIVER", topic: .globalDriver)
                        Text(viewModel.globalDriver?.category.localizedTitle ?? "--")
                            .font(.system(size: 16, weight: .bold, design: .rounded))
                            .foregroundStyle(Color.white.opacity(0.95))
                            .lineLimit(1)
                        Text("Impact \(viewModel.globalDriver?.scorePercent ?? 0)")
                            .font(.system(size: 11, weight: .semibold, design: .rounded))
                            .foregroundStyle((viewModel.globalDriver?.category.tint ?? .white).opacity(0.92))
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                .buttonStyle(.plain)
                .frame(maxWidth: .infinity, alignment: .leading)
            }

            infoHeading("WORLD STORY", topic: .worldStory)
            Text(viewModel.worldStoryText)
                .font(.system(size: 12, weight: .medium, design: .rounded))
                .foregroundStyle(Color.white.opacity(0.90))
                .lineLimit(2)

            headerShockDetector

            HStack(spacing: 8) {
                Spacer(minLength: 0)
                Text("News \(viewModel.newsSourceLabel) \(timeString(viewModel.newsUpdatedAt))")
                    .font(.system(size: 10, weight: .medium, design: .rounded))
                    .foregroundStyle(Color.white.opacity(0.52))
                    .lineLimit(1)
                Text("Markets \(viewModel.marketSourceLabel) \(timeString(viewModel.marketUpdatedAt))")
                    .font(.system(size: 10, weight: .medium, design: .rounded))
                    .foregroundStyle(Color.white.opacity(0.52))
                    .lineLimit(1)
                liveBadge
            }
        }
        .padding(12)
        .background(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(Color.white.opacity(0.03))
                .overlay(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .stroke(Color.white.opacity(0.14), lineWidth: 0.8)
                )
        )
    }

    private var headerShockDetector: some View {
        let shock = viewModel.shockResult
        return HStack(spacing: 8) {
            infoHeading("SHOCK DETECTOR", topic: .shockDetector)

            if shock.isDetected, let theme = shock.themeKind {
                Text("⚡ SHOCK DETECTED")
                    .font(.system(size: 10, weight: .bold, design: .rounded))
                    .foregroundStyle(Color.orange.opacity(0.96))
                Text(shock.label)
                    .font(.system(size: 11, weight: .bold, design: .rounded))
                    .foregroundStyle(Color.white.opacity(0.94))
                Text("Severity \(shock.scorePercent)")
                    .font(.system(size: 10, weight: .semibold, design: .rounded))
                    .foregroundStyle(theme.newsCategory.tint.opacity(0.95))
            } else {
                Text("No major shock")
                    .font(.system(size: 11, weight: .semibold, design: .rounded))
                    .foregroundStyle(Color.white.opacity(0.86))
                Text("Stable state")
                    .font(.system(size: 10, weight: .medium, design: .rounded))
                    .foregroundStyle(Color.white.opacity(0.58))
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
        .background(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(shock.isDetected ? Color.orange.opacity(0.10) : Color.white.opacity(0.03))
                .overlay(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .stroke(shock.isDetected ? Color.orange.opacity(0.58) : Color.white.opacity(0.16), lineWidth: 0.8)
                )
        )
    }

    private var worldStatusPanel: some View {
        VStack(alignment: .leading, spacing: 7) {
            Text("WORLD STATUS")
                .font(.system(size: 10, weight: .semibold, design: .rounded))
                .tracking(1.2)
                .foregroundStyle(Color.white.opacity(0.62))

            Text(worldStatusLabel)
                .font(.system(size: 15, weight: .bold, design: .rounded))
                .foregroundStyle(Color.white.opacity(0.92))
                .lineLimit(1)

            HStack(spacing: 6) {
                Text("Main drivers today")
                    .font(.system(size: 10, weight: .medium, design: .rounded))
                    .foregroundStyle(Color.white.opacity(0.58))
                ForEach(worldStatusDrivers.prefix(3), id: \.self) { category in
                    Text(category.localizedTitle)
                        .font(.system(size: 10, weight: .semibold, design: .rounded))
                        .padding(.horizontal, 7)
                        .padding(.vertical, 3)
                        .background(
                            Capsule(style: .continuous)
                                .fill(category.tint.opacity(0.20))
                                .overlay(
                                    Capsule(style: .continuous)
                                        .stroke(category.tint.opacity(0.50), lineWidth: 0.8)
                                )
                        )
                        .foregroundStyle(Color.white.opacity(0.88))
                }
                Spacer(minLength: 0)
            }

            if activePage == 0 {
                Text("Swipe left for Macro View")
                    .font(.system(size: 10, weight: .medium, design: .rounded))
                    .foregroundStyle(Color.white.opacity(0.46))
                    .frame(maxWidth: .infinity, alignment: .trailing)
            }
        }
        .padding(12)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(Color.white.opacity(0.03))
                .overlay(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .stroke(Color.white.opacity(0.14), lineWidth: 0.8)
                )
        )
    }

    private var worldSnapshotPanel: some View {
        let snapshot = viewModel.worldSnapshot
        return VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .firstTextBaseline) {
                Text("WORLD SNAPSHOT")
                    .font(.system(size: 10, weight: .semibold, design: .rounded))
                    .tracking(1.2)
                    .foregroundStyle(Color.white.opacity(0.62))
                Spacer(minLength: 0)
                Text(snapshot.title)
                    .font(.system(size: 10, weight: .medium, design: .rounded))
                    .foregroundStyle(Color.white.opacity(0.44))
            }

            FlexibleSnapshotTags(labels: snapshot.labels)
        }
        .padding(12)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(Color.white.opacity(0.03))
                .overlay(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .stroke(Color.white.opacity(0.14), lineWidth: 0.8)
                )
        )
    }

    private var dailySignalPanel: some View {
        let signal = viewModel.dailySignal
        return Button {
            handleDailySignalTap(signal)
        } label: {
            VStack(alignment: .leading, spacing: 7) {
                Text("TODAY'S SIGNAL")
                    .font(.system(size: 10, weight: .semibold, design: .rounded))
                    .tracking(1.2)
                    .foregroundStyle(Color.white.opacity(0.62))

                Text(signal.headline)
                    .font(.system(size: 15, weight: .bold, design: .rounded))
                    .foregroundStyle(Color.white.opacity(0.93))
                    .lineLimit(1)

                VStack(alignment: .leading, spacing: 3) {
                    ForEach(signal.drivers.prefix(3), id: \.self) { driver in
                        Text("• \(driver)")
                            .font(.system(size: 11, weight: .medium, design: .rounded))
                            .foregroundStyle(Color.white.opacity(0.75))
                            .lineLimit(1)
                    }
                }
            }
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(Color.white.opacity(0.03))
                    .overlay(
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .stroke(signal.theme.newsCategory.tint.opacity(0.42), lineWidth: 0.9)
                    )
            )
        }
        .buttonStyle(.plain)
    }

    private var todayInsightPanel: some View {
        let insights = Array(viewModel.freeInsights.prefix(3))
        return VStack(alignment: .leading, spacing: 7) {
            Text("TODAY'S INSIGHT")
                .font(.system(size: 10, weight: .semibold, design: .rounded))
                .tracking(1.2)
                .foregroundStyle(Color.white.opacity(0.62))

            if insights.isEmpty {
                Text("・世界構造の洞察を準備中です")
                    .font(.system(size: 12, weight: .medium, design: .rounded))
                    .foregroundStyle(Color.white.opacity(0.72))
            } else {
                VStack(alignment: .leading, spacing: 5) {
                    ForEach(insights) { insight in
                        Text("・\(insight.body)")
                            .font(.system(size: 12, weight: .medium, design: .rounded))
                            .foregroundStyle(Color.white.opacity(0.78))
                            .lineLimit(2)
                    }
                }
            }
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(Color.white.opacity(0.03))
                .overlay(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .stroke(Color.white.opacity(0.14), lineWidth: 0.8)
                )
        )
    }

    @ViewBuilder
    private var themeSummaryPanel: some View {
        if let selectedTheme {
            let category = selectedTheme.newsCategory
            let importance = themeImportance(for: selectedTheme)
            let markets = Array(CategoryClassifier.impactTargets(for: category).prefix(2))
            let companies = Array(viewModel.companyNodes(for: selectedTheme).prefix(2))

            VStack(alignment: .leading, spacing: 8) {
                Text("テーマ概要")
                    .font(.system(size: 10, weight: .semibold, design: .rounded))
                    .tracking(1.2)
                    .foregroundStyle(Color.white.opacity(0.62))

                Text(category.localizedTitle)
                    .font(.system(size: 17, weight: .bold, design: .rounded))
                    .foregroundStyle(Color.white.opacity(0.94))
                    .lineLimit(1)

                Text("重要度: \(importanceLabelJa(for: importance)) (\(Int((importance * 100).rounded())))")
                    .font(.system(size: 11, weight: .semibold, design: .rounded))
                    .foregroundStyle(category.tint.opacity(0.95))
                    .lineLimit(1)

                Text("関連市場: \(markets.map { $0.rawValue }.joined(separator: ", "))")
                    .font(.system(size: 11, weight: .medium, design: .rounded))
                    .foregroundStyle(Color.white.opacity(0.72))
                    .lineLimit(2)
                    .lineSpacing(2)

                Text("主要企業: \(companies.map { $0.name }.joined(separator: ", "))")
                    .font(.system(size: 11, weight: .medium, design: .rounded))
                    .foregroundStyle(Color.white.opacity(0.72))
                    .lineLimit(2)
                    .lineSpacing(2)
            }
            .padding(14)
            .background(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(Color.white.opacity(0.035))
                    .overlay(
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .stroke(category.tint.opacity(0.52), lineWidth: 0.9)
                    )
            )
        }
    }

    @ViewBuilder
    private var topStoryPanel: some View {
        if let selectedTheme {
            let category = selectedTheme.newsCategory
            if let story = viewModel.bannerNews(for: selectedTheme) {
                VStack(alignment: .leading, spacing: 8) {
                    Text("主因ニュース")
                        .font(.system(size: 10, weight: .semibold, design: .rounded))
                        .tracking(1.2)
                        .foregroundStyle(Color.white.opacity(0.62))

                    Text(story.title)
                        .font(.system(size: 13, weight: .semibold, design: .rounded))
                        .foregroundStyle(Color.white.opacity(0.94))
                        .lineLimit(2)

                    HStack(spacing: 6) {
                        Text("ソース: \(story.source)")
                            .font(.system(size: 10, weight: .medium, design: .rounded))
                            .foregroundStyle(Color.white.opacity(0.60))
                        Text("時刻: \(timeString(story.publishedAt))")
                            .font(.system(size: 10, weight: .medium, design: .rounded))
                            .foregroundStyle(Color.white.opacity(0.60))
                        Spacer(minLength: 0)
                    }
                }
                .padding(14)
                .background(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .fill(Color.white.opacity(0.035))
                        .overlay(
                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                .stroke(category.tint.opacity(0.52), lineWidth: 0.9)
                        )
                )
            }
        }
    }

    private var headerTitleRow: some View {
        VStack(spacing: 8) {
            HStack {
                Spacer()
                liveBadge
            }
            .padding(.horizontal, 2)
            VStack(alignment: .center, spacing: 3) {
                Text("ResonaCausalBoard")
                    .font(.system(size: 29, weight: .bold, design: .rounded))
                    .foregroundStyle(Color.white.opacity(0.98))
                Text("Causal Pressure Board")
                    .font(.system(size: 13, weight: .medium, design: .rounded))
                    .foregroundStyle(Color.white.opacity(0.62))
                    .multilineTextAlignment(.center)
            }
        }
        .frame(maxWidth: .infinity)
    }

    private var liveBadge: some View {
        Text(liveStatusText)
            .font(.system(size: 11, weight: .bold, design: .rounded))
            .padding(.horizontal, 10)
            .padding(.vertical, 5)
            .background(
                Capsule(style: .continuous)
                    .fill(liveBadgeFill)
                    .overlay(
                        Capsule(style: .continuous)
                            .stroke(liveBadgeStroke, lineWidth: 0.8)
                    )
            )
            .foregroundStyle(liveBadgeForeground)
    }

    private var headerStatusRow: some View {
        HStack(spacing: 12) {
            Text("News: \(viewModel.newsSourceLabel)")
            Text("updated \(timeString(viewModel.newsUpdatedAt))")
            Text("Markets: \(viewModel.marketSourceLabel)")
            Text("updated \(timeString(viewModel.marketUpdatedAt))")
        }
        .font(.system(size: 11, weight: .medium, design: .rounded))
        .foregroundStyle(Color.white.opacity(0.56))
        .frame(maxWidth: .infinity)
    }

    private var explanation: some View {
        ExplanationBannerView(text: viewModel.topExplanation)
    }

    private var globalTensionPanel: some View {
        let result = viewModel.globalTension
        return VStack(alignment: .leading, spacing: 8) {
            Text("GLOBAL TENSION")
                .font(.system(size: 11, weight: .semibold, design: .rounded))
                .tracking(1.5)
                .foregroundStyle(Color.white.opacity(0.62))
            HStack(alignment: .firstTextBaseline, spacing: 10) {
                Text("\(result.scorePercent)")
                    .font(.system(size: 30, weight: .bold, design: .rounded))
                    .foregroundStyle(tensionColor(for: result.level))
                Text(result.level.label)
                    .font(.system(size: 14, weight: .semibold, design: .rounded))
                    .foregroundStyle(Color.white.opacity(0.84))
                Spacer()
            }
        }
        .padding(12)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(Color.white.opacity(0.04))
                .overlay(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .stroke(tensionColor(for: result.level).opacity(0.48), lineWidth: 0.9)
                )
        )
    }

    private var worldStoryPanel: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("WORLD STORY")
                .font(.system(size: 11, weight: .semibold, design: .rounded))
                .tracking(1.5)
                .foregroundStyle(Color.white.opacity(0.62))
            Text(viewModel.worldStoryText)
                .font(.system(size: 13, weight: .medium, design: .rounded))
                .foregroundStyle(Color.white.opacity(0.92))
                .lineLimit(2)
        }
        .padding(12)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(Color.white.opacity(0.03))
                .overlay(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .stroke(Color.white.opacity(0.14), lineWidth: 0.8)
                )
        )
    }

    private func shockDetectorPanel() -> some View {
        let shock = viewModel.shockResult
        return Button {
            guard let theme = shock.themeKind else { return }
            handleGlobalDriverTap(theme: theme)
        } label: {
            VStack(alignment: .leading, spacing: 7) {
                Text("SHOCK DETECTOR")
                    .font(.system(size: 11, weight: .semibold, design: .rounded))
                    .tracking(1.5)
                    .foregroundStyle(Color.white.opacity(0.62))
                if shock.isDetected, let theme = shock.themeKind {
                    Text("⚡ SHOCK DETECTED")
                        .font(.system(size: 12, weight: .bold, design: .rounded))
                        .foregroundStyle(Color.orange.opacity(0.95))
                    Text(shock.label)
                        .font(.system(size: 16, weight: .bold, design: .rounded))
                        .foregroundStyle(Color.white.opacity(0.95))
                    Text("影響度 \(shock.scorePercent)")
                        .font(.system(size: 12, weight: .semibold, design: .rounded))
                        .foregroundStyle(theme.newsCategory.tint.opacity(0.95))
                } else {
                    Text("No major shock")
                        .font(.system(size: 15, weight: .semibold, design: .rounded))
                        .foregroundStyle(Color.white.opacity(0.88))
                    Text("Stable state")
                        .font(.system(size: 12, weight: .medium, design: .rounded))
                        .foregroundStyle(Color.white.opacity(0.58))
                }
            }
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(shock.isDetected ? Color.orange.opacity(0.10) : Color.white.opacity(0.03))
                    .overlay(
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .stroke(shock.isDetected ? Color.orange.opacity(0.55) : Color.white.opacity(0.12), lineWidth: 0.9)
                    )
            )
        }
        .buttonStyle(.plain)
        .disabled(!shock.isDetected)
    }

    private var strongestNewsPanel: some View {
        Group {
            if
                let category = activeCategoryForPanel,
                let news = activeNewsForPanel
            {
                let isHighlightedNews = highlightedChain?.newsId == news.id
                VStack(alignment: .center, spacing: 8) {
                    HStack {
                        Text(selectedTheme == nil ? "主因ニュース" : "選択カテゴリニュース")
                            .font(.system(size: 11, weight: .semibold, design: .rounded))
                            .tracking(1.2)
                            .foregroundStyle(Color.white.opacity(0.62))
                        Spacer()
                        HStack(spacing: 5) {
                            ForEach(activeMarketsForPanel.prefix(2), id: \.self) { market in
                                Text(market.rawValue)
                                    .font(.system(size: 9, weight: .bold, design: .rounded))
                                    .padding(.horizontal, 6)
                                    .padding(.vertical, 2)
                                    .background(
                                        Capsule(style: .continuous)
                                            .fill(Color.white.opacity(0.10))
                                            .overlay(
                                                Capsule(style: .continuous)
                                                    .stroke(Color.white.opacity(0.25), lineWidth: 0.7)
                                            )
                                    )
                                    .foregroundStyle(Color.white.opacity(0.88))
                            }
                        }
                    }
                    Text(news.title)
                        .font(.system(size: 14, weight: .semibold, design: .rounded))
                        .foregroundStyle(Color.white.opacity(0.95))
                        .lineLimit(2)
                        .multilineTextAlignment(.center)
                    Text("\(news.source) / \(timeString(news.publishedAt)) / \(category.localizedTitle)")
                        .font(.system(size: 11, weight: .medium, design: .rounded))
                        .foregroundStyle(Color.white.opacity(0.62))
                }
                .padding(12)
                .frame(maxWidth: .infinity)
                .background(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .fill(Color.white.opacity(isHighlightedNews ? 0.09 : 0.04))
                        .overlay(
                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                .stroke(category.tint.opacity(isHighlightedNews ? 0.82 : 0.48), lineWidth: isHighlightedNews ? 1.3 : 0.9)
                        )
                )
                .opacity((highlightedChain == nil || isHighlightedNews) ? 1.0 : 0.84)
            }
        }
    }

    private var relatedNewsPanel: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                layerTitle("関連ニュース")
                Spacer()
                if let category = activeCategoryForPanel {
                    Text(category.localizedTitle)
                        .font(.system(size: 10, weight: .semibold, design: .rounded))
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(
                            Capsule(style: .continuous)
                                .fill(category.tint.opacity(0.20))
                                .overlay(
                                    Capsule(style: .continuous)
                                        .stroke(category.tint.opacity(0.58), lineWidth: 0.8)
                                )
                        )
                        .foregroundStyle(Color.white.opacity(0.90))
                }
            }
            if isUsingThemeFallbackNews {
                Text("該当ニュースが少ないため近い関連テーマを補助表示")
                    .font(.system(size: 10, weight: .medium, design: .rounded))
                    .foregroundStyle(Color.white.opacity(0.56))
            }
            VStack(spacing: 7) {
                ForEach(Array(filteredRelatedNews.prefix(5)), id: \.id) { item in
                    if let url = item.url {
                        Link(destination: url) {
                            relatedNewsRow(item: item)
                        }
                        .buttonStyle(.plain)
                    } else {
                        relatedNewsRow(item: item)
                    }
                }
                if filteredRelatedNews.isEmpty {
                    Text("該当ニュースを待機中")
                        .font(.system(size: 12, weight: .medium, design: .rounded))
                        .foregroundStyle(Color.white.opacity(0.54))
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.vertical, 6)
                }
            }
            .padding(12)
            .background(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(Color.white.opacity(0.03))
                    .overlay(
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .stroke(Color.white.opacity(0.14), lineWidth: 0.8)
                    )
            )
        }
    }

    private var flowLegend: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("波紋: ニュース起点の影響")
            Text("面積: テーマ勢力の強さ")
            Text("市場カード反応: 結果")
            Text("下部の帯: 直近推移(Time Ribbon)")
        }
        .font(.system(size: 11, weight: .medium, design: .rounded))
        .foregroundStyle(Color.white.opacity(0.66))
        .padding(10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(Color.white.opacity(0.05))
                .overlay(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .stroke(Color.white.opacity(0.15), lineWidth: 0.8)
                )
        )
    }

    private func topLayer(fieldHeight: CGFloat) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                layerTitle("THEME PRESSURE MAP")
                Spacer()
                infoButton(.themePressureMap)
            }
            GeometryReader { proxy in
                NewsPressureFieldView(
                    cells: viewModel.positionedCells,
                    selectedTheme: selectedTheme,
                    causalHighlightedTheme: highlightedChain?.themeKind,
                    globalDriverTheme: viewModel.globalDriver?.theme,
                    shockHighlightedTheme: viewModel.shockResult.themeKind,
                    onSelectTheme: handleThemeTap
                )
                .onAppear {
                    viewModel.updateLayoutIfNeeded(fieldSize: proxy.size)
                }
                .onChange(of: proxy.size) { _, newSize in
                    viewModel.updateLayoutIfNeeded(fieldSize: newSize)
                }
            }
            .frame(height: fieldHeight)
            .overlay(alignment: .topLeading) {
                if !hasSeenThemeTooltip {
                    miniTooltip("テーマをタップすると、関連ニュースと企業を深掘りできます。")
                        .padding(.top, 6)
                        .padding(.leading, 6)
                        .onTapGesture { hasSeenThemeTooltip = true }
                }
            }
        }
    }

    @ViewBuilder
    private func globalDriverLayer() -> some View {
        if let driver = viewModel.globalDriver {
            GlobalDriverView(driver: driver) {
                handleGlobalDriverTap(theme: driver.theme)
            }
        }
    }

    private func middleLayer(flowHeight: CGFloat) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                layerTitle("CAUSAL FLOW (SUPPORT)")
                Spacer()
                Button {
                    showFlowLegend.toggle()
                } label: {
                    Image(systemName: "info.circle")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(Color.white.opacity(0.78))
                }
                .buttonStyle(.plain)
            }
            CausalFlowLayerView(strongestChain: viewModel.displayChain(for: selectedTheme))
            .frame(height: flowHeight)
            .background(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(Color.white.opacity(0.02))
                    .overlay(
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .stroke(Color.white.opacity(0.10), lineWidth: 0.8)
                    )
            )
            if showFlowLegend {
                flowLegend
            }
        }
    }

    private var companyLayer: some View {
        CompanyLayerView(
            theme: focusedThemeForLayer,
            companies: viewModel.companyNodes(for: selectedTheme),
            highlightedCompanyIDs: highlightedCompanyIDsForDisplay,
            causalMarketIDs: selectedCausalMarketIDs,
            flowStrength: selectedFlowStrength,
            accentTint: selectedTheme?.newsCategory.tint,
            onInfo: { helpTopic = .companyLayer }
        )
    }

    @ViewBuilder
    private var timelineLayer: some View {
        if let theme = selectedTheme ?? viewModel.focusedTheme(for: nil) {
            let events = viewModel.timelineEvents(for: theme)
            if !events.isEmpty {
                CausalTimelineView(
                    theme: theme,
                    events: events,
                    highlightedEventIDs: highlightedChain?.timelineEventIds ?? [],
                    onInfo: { helpTopic = .causalTimeline }
                )
                .overlay(alignment: .topLeading) {
                    if !hasSeenTimelineTooltip {
                        miniTooltip("ニュース→テーマ→企業→市場の時間差を確認できます。")
                            .padding(.top, 2)
                            .padding(.leading, 2)
                            .onTapGesture { hasSeenTimelineTooltip = true }
                    }
                }
            } else {
                timelinePlaceholder
            }
        } else {
            timelinePlaceholder
        }
    }

    private var timelinePlaceholder: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                layerTitle("CAUSAL TIMELINE")
                Spacer()
                infoButton(.causalTimeline)
            }
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(Color.white.opacity(0.03))
                .overlay(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .stroke(Color.white.opacity(0.13), lineWidth: 0.8)
                )
                .overlay(alignment: .leading) {
                    Text("タイムラインを準備中")
                        .font(.system(size: 11, weight: .medium, design: .rounded))
                        .foregroundStyle(Color.white.opacity(0.54))
                        .padding(.horizontal, 10)
                }
        }
    }

    private func bottomLayer(height: CGFloat) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                layerTitle("4 MARKETS")
                Spacer()
                infoButton(.markets)
                infoButton(.marketPulse)
            }
            MarketBarView(
                markets: viewModel.markets,
                trendHistory: viewModel.marketTrendHistory,
                drivers: viewModel.marketDrivers,
                pulses: viewModel.marketPulses(for: selectedTheme),
                highlightedMarkets: selectedCausalMarketIDs.isEmpty ? nil : selectedCausalMarketIDs,
                pulsePhase: viewModel.pulsePhase,
                shouldDimNonHighlighted: selectedTheme != nil || !selectedCausalMarketIDs.isEmpty,
                selectedMarket: $selectedMarket
            )
                .frame(height: max(58, height - 18))
                .overlay(alignment: .topLeading) {
                    if !hasSeenMarketTooltip {
                        miniTooltip("Pulse は市場が受けるテーマ圧力の強さです。")
                            .padding(.top, 4)
                            .padding(.leading, 2)
                            .onTapGesture { hasSeenMarketTooltip = true }
                    }
                }
        }
        .frame(height: height)
    }

    private func relatedNewsRow(item: NewsItem) -> some View {
        HStack(alignment: .top, spacing: 8) {
            Circle()
                .fill(item.category.tint.opacity(0.84))
                .frame(width: 6, height: 6)
                .padding(.top, 5)
            VStack(alignment: .leading, spacing: 2) {
                Text(item.title)
                    .font(.system(size: 12, weight: .medium, design: .rounded))
                    .foregroundStyle(Color.white.opacity(0.92))
                    .lineLimit(2)
                Text("\(item.source) / \(timeString(item.publishedAt))")
                    .font(.system(size: 10, weight: .medium, design: .rounded))
                    .foregroundStyle(Color.white.opacity(0.56))
            }
            Spacer(minLength: 0)
            if item.url != nil {
                Image(systemName: "arrow.up.right.square")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(Color.white.opacity(0.58))
            }
        }
    }

    private var selectedCausalMarketIDs: Set<MarketKind> {
        if let link = selectedThemeCausalLink {
            return Set(link.markets)
        }
        if let ids = highlightedChain?.marketIds, !ids.isEmpty {
            return ids
        }
        if let market = viewModel.highlightedMarket {
            return [market]
        }
        return []
    }

    private var highlightedCompanyIDsForDisplay: Set<String>? {
        if let link = selectedThemeCausalLink {
            let ids = Set(link.companies)
            return ids.isEmpty ? nil : ids
        }
        return highlightedChain?.companyIds
    }

    private var selectedFlowStrength: Double {
        guard let selectedTheme else { return 0.42 }
        let themePressure = themeImportance(for: selectedTheme)
        let companyImportance = viewModel.companyNodes(for: selectedTheme).prefix(3).map(\.score).reduce(0.0, +) / 3.0
        let marketReaction: Double = {
            let targets = CategoryClassifier.impactTargets(for: selectedTheme.newsCategory).prefix(2)
            guard !targets.isEmpty else { return 0.0 }
            let values = targets.compactMap { market in
                viewModel.markets.first(where: { $0.id == market })?.activePressure
            }
            guard !values.isEmpty else { return 0.0 }
            return values.reduce(0.0, +) / Double(values.count)
        }()
        return min(1.0, max(0.0, themePressure * 0.45 + companyImportance * 0.30 + marketReaction * 0.25))
    }

    private var causalInsightPanel: some View {
        let theme = selectedTheme ?? focusedThemeForLayer ?? .energy
        let link = selectedThemeCausalLink ?? ThemeCompanyMarketLink(
            theme: theme,
            companies: Array(viewModel.companyNodes(for: theme).prefix(3).map(\.id)),
            markets: Array(CategoryClassifier.impactTargets(for: theme.newsCategory).prefix(2))
        )
        let companies = Array(viewModel.companyNodes(for: theme).filter { link.companies.contains($0.id) }.prefix(2))
        let markets = Array(link.markets.prefix(2))
        let risk = markets.last?.rawValue ?? (viewModel.highlightedMarket?.rawValue ?? "US10Y")

        return VStack(alignment: .leading, spacing: 8) {
            HStack {
                layerTitle("INSIGHT")
                Spacer()
                Text(theme.newsCategory.localizedTitle + " THEME")
                    .font(.system(size: 10, weight: .semibold, design: .rounded))
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(
                        Capsule(style: .continuous)
                            .fill(theme.newsCategory.tint.opacity(0.20))
                            .overlay(
                                Capsule(style: .continuous)
                                    .stroke(theme.newsCategory.tint.opacity(0.55), lineWidth: 0.8)
                            )
                    )
                    .foregroundStyle(Color.white.opacity(0.90))
            }
            CausalStructureInsightCard(
                theme: theme,
                companies: companies,
                markets: markets,
                riskLabel: risk,
                flowStrength: selectedFlowStrength
            )
        }
    }

    private var selectedThemeCausalLink: ThemeCompanyMarketLink? {
        guard let theme = selectedTheme else { return nil }
        let companies = Array(viewModel.companyNodes(for: theme).prefix(3).map(\.id))
        let markets = Array(CategoryClassifier.impactTargets(for: theme.newsCategory).prefix(2))
        return ThemeCompanyMarketLink(theme: theme, companies: companies, markets: markets)
    }

    private func layerTitle(_ text: String) -> some View {
        Text(text)
            .font(.system(size: 11, weight: .semibold, design: .rounded))
            .tracking(1.6)
            .foregroundStyle(Color.white.opacity(0.62))
    }

    private func timeString(_ date: Date?) -> String {
        guard let date else { return "--:--" }
        return Self.timeFormatter.string(from: date)
    }

    private static let timeFormatter: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "HH:mm"
        return f
    }()

    private var liveStatusText: String {
        viewModel.marketStatus.label
    }

    private var liveBadgeFill: Color {
        switch viewModel.marketStatus {
        case .live:
            return Color.green.opacity(0.24)
        case .partial:
            return Color.blue.opacity(0.22)
        case .delayed:
            return Color.orange.opacity(0.24)
        case .unavailable:
            return Color.red.opacity(0.22)
        }
    }

    private var liveBadgeStroke: Color {
        switch viewModel.marketStatus {
        case .live:
            return Color.green.opacity(0.55)
        case .partial:
            return Color.blue.opacity(0.52)
        case .delayed:
            return Color.orange.opacity(0.55)
        case .unavailable:
            return Color.red.opacity(0.50)
        }
    }

    private var liveBadgeForeground: Color {
        switch viewModel.marketStatus {
        case .live:
            return Color.green.opacity(0.95)
        case .partial:
            return Color.blue.opacity(0.95)
        case .delayed:
            return Color.orange.opacity(0.95)
        case .unavailable:
            return Color.red.opacity(0.92)
        }
    }

    private var activeCategoryForPanel: NewsCategory? {
        selectedTheme?.newsCategory ?? viewModel.strongestCategory
    }

    private var activeNewsForPanel: NewsItem? {
        viewModel.bannerNews(for: selectedTheme)
    }

    private var activeMarketsForPanel: [MarketKind] {
        if let selectedTheme {
            return Array(CategoryClassifier.impactTargets(for: selectedTheme.newsCategory).prefix(2))
        }
        return viewModel.strongestChain?.markets ?? []
    }

    private var filteredRelatedNews: [NewsItem] {
        viewModel.relatedNews(for: selectedTheme)
    }

    private var isUsingThemeFallbackNews: Bool {
        guard let selectedTheme else { return false }
        return filteredRelatedNews.contains(where: { $0.category != selectedTheme.newsCategory })
    }

    private var focusedThemeForLayer: ThemeKind? {
        viewModel.focusedTheme(for: selectedTheme)
    }

    private var selectedThemeFocusedMarket: MarketKind? {
        guard let selectedTheme else { return nil }
        return CategoryClassifier.impactTargets(for: selectedTheme.newsCategory).first
    }

    private var causalForecastSnapshot: CausalForecastSnapshot {
        let chain = viewModel.displayChain(for: selectedTheme) ?? viewModel.strongestChain
        let resolvedTheme = selectedTheme ?? viewModel.focusedTheme(for: nil) ?? viewModel.globalDriver?.theme ?? .energy
        let market = chain?.markets.first ?? CategoryClassifier.impactTargets(for: resolvedTheme.newsCategory).first ?? .sp500
        let newsTitle = chain?.newsA.title ?? viewModel.strongestNews?.title ?? "Global risk signals are shifting"
        let macro = macroStep(for: resolvedTheme.newsCategory)
        let marketStep = marketStep(for: market, macro: macro)
        let impact = marketImpactSummary(for: market)
        return CausalForecastSnapshot(
            news: newsTitle,
            theme: resolvedTheme,
            macro: macro,
            market: market,
            marketStep: marketStep,
            impact: impact
        )
    }

    private var capitalFlowSnapshot: CapitalFlowSnapshot {
        let theme = selectedTheme ?? viewModel.focusedTheme(for: nil) ?? viewModel.globalDriver?.theme ?? .energy
        let companies = Array(viewModel.companyNodes(for: theme).prefix(3))
        let market = viewModel.displayChain(for: selectedTheme)?.markets.first
            ?? CategoryClassifier.impactTargets(for: theme.newsCategory).first
            ?? .sp500
        return CapitalFlowSnapshot(theme: theme, companies: companies, market: market)
    }

    private var shockRadarSnapshot: ShockRadarSnapshot {
        let geo = viewModel.themePressures[.geopolitics, default: 0.0]
        let energy = viewModel.themePressures[.energy, default: 0.0]
        let finance = viewModel.themePressures[.finance, default: 0.0]
        let avgVol = {
            guard !viewModel.markets.isEmpty else { return 0.0 }
            let raw = viewModel.markets.reduce(0.0) { $0 + abs($1.changePercent) } / Double(viewModel.markets.count)
            return min(1.0, raw / 2.5)
        }()
        let score = min(1.0, max(0.0, geo * 0.32 + energy * 0.28 + finance * 0.20 + avgVol * 0.20))
        let level: String
        switch score {
        case ..<0.25: level = "LOW"
        case ..<0.50: level = "MODERATE"
        case ..<0.75: level = "ELEVATED"
        default: level = "HIGH"
        }
        return ShockRadarSnapshot(score: score, label: level)
    }

    private var premiumInsightsForDisplay: [InsightItem] {
        guard let selectedTheme else { return viewModel.premiumInsights }
        let category = selectedTheme.newsCategory
        let companies = Array(viewModel.companyNodes(for: selectedTheme).prefix(3)).map(\.name)
        let markets = Array(CategoryClassifier.impactTargets(for: category).prefix(2))
        let marketText = markets.map(\.rawValue).joined(separator: ", ")
        let companyText = companies.isEmpty ? "主要企業" : companies.joined(separator: " / ")
        return [
            InsightItem(
                level: .premium,
                type: .macro,
                title: "MACRO INSIGHT",
                body: "\(category.localizedTitle)はマクロの主導テーマで、金利とリスク許容度の変化が\(marketText)への波及速度を左右します。",
                relatedTheme: selectedTheme,
                relatedCompanies: companies,
                relatedMarkets: markets
            ),
            InsightItem(
                level: .premium,
                type: .theme,
                title: "THEME INSIGHT",
                body: "\(category.localizedTitle)の強さは\(companyText)を中心とした企業群に支えられ、テーマ圧力が市場へ伝播しています。",
                relatedTheme: selectedTheme,
                relatedCompanies: companies,
                relatedMarkets: markets
            ),
            InsightItem(
                level: .premium,
                type: .risk,
                title: "RISK INSIGHT",
                body: "\(category.localizedTitle)がさらに加速した場合、一次波及の後に\(marketText)で二次的なボラティリティ拡大が起きる可能性があります。",
                relatedTheme: selectedTheme,
                relatedCompanies: companies,
                relatedMarkets: markets
            )
        ]
    }

    private func macroStep(for category: NewsCategory) -> String {
        switch category {
        case .geopolitics: return "Risk premia expansion"
        case .energy: return "Inflation pressure"
        case .finance: return "Liquidity repricing"
        case .ai: return "Tech capex acceleration"
        case .semiconductor: return "Supply chain repricing"
        case .consumer: return "Demand rotation"
        case .realEstate: return "Credit sensitivity"
        case .pharma: return "Defensive rotation"
        case .ev: return "Industrial transition"
        case .spaceDefense: return "Fiscal defense expansion"
        }
    }

    private func marketStep(for market: MarketKind, macro: String) -> String {
        switch market {
        case .nikkei: return "Export beta repricing"
        case .topix: return "Domestic breadth rotation"
        case .usdjpy: return "Yield differential move"
        case .sp500: return "\(macro) / Growth multiple shift"
        }
    }

    private func marketImpactSummary(for market: MarketKind) -> String {
        switch market {
        case .nikkei: return "Nikkei rotation risk"
        case .topix: return "TOPIX breadth shift"
        case .usdjpy: return "USDJPY upside volatility"
        case .sp500: return "NASDAQ downside risk"
        }
    }

    private func handleThemeTap(_ kind: ThemeKind) {
        print("[TAP] tapped=\(kind.rawValue) before=\(String(describing: selectedTheme))")
        selectedTheme = (selectedTheme == kind ? nil : kind)
        print("[STATE] after=\(String(describing: selectedTheme))")
    }

    private func handleGlobalDriverTap(theme: ThemeKind) {
        selectedTheme = theme
    }

    private func handleDailySignalTap(_ signal: DailySignal) {
        withAnimation(.easeInOut(duration: 0.35)) {
            selectedTheme = signal.theme
        }
    }

    private func refreshHighlightedChain(animated: Bool = true) {
        let next = viewModel.highlightedChain(for: selectedTheme)
        if animated {
            withAnimation(.easeInOut(duration: 0.45)) {
                highlightedChain = next
            }
        } else {
            highlightedChain = next
        }
    }

    private func marketSnapshot(for market: MarketKind) -> MarketNode? {
        viewModel.markets.first(where: { $0.id == market })
    }

    private func primaryDriver(for market: MarketKind) -> NewsCategory? {
        viewModel.marketDrivers[market]?.first
    }

    private func tensionColor(for level: GlobalTensionLevel) -> Color {
        switch level {
        case .calm:
            return Color(red: 0.34, green: 0.66, blue: 0.98)
        case .stable:
            return Color(red: 0.38, green: 0.82, blue: 0.52)
        case .elevated:
            return Color(red: 0.92, green: 0.67, blue: 0.28)
        case .high:
            return Color(red: 0.92, green: 0.36, blue: 0.33)
        case .shockState:
            return Color(red: 0.78, green: 0.20, blue: 0.20)
        }
    }

    private func infoHeading(_ title: String, topic: HelpTopic) -> some View {
        HStack(spacing: 4) {
            Text(title)
                .font(.system(size: 10, weight: .semibold, design: .rounded))
                .tracking(1.2)
                .foregroundStyle(Color.white.opacity(0.62))
            infoButton(topic)
        }
    }

    private func infoButton(_ topic: HelpTopic) -> some View {
        Button {
            helpTopic = topic
        } label: {
            Image(systemName: "info.circle")
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(Color.white.opacity(0.72))
        }
        .buttonStyle(.plain)
    }

    private func miniTooltip(_ text: String) -> some View {
        Text(text)
            .font(.system(size: 10, weight: .medium, design: .rounded))
            .foregroundStyle(Color.white.opacity(0.90))
            .padding(.horizontal, 8)
            .padding(.vertical, 6)
            .background(
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(Color.black.opacity(0.42))
                    .overlay(
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .stroke(Color.white.opacity(0.24), lineWidth: 0.7)
                    )
            )
    }

    private var worldStatusLabel: String {
        let tension = viewModel.globalTension.score
        if tension < 0.25 { return "Stable" }
        if tension < 0.5 { return "Active" }
        if tension < 0.75 { return "Elevated tension" }
        return "High global tension"
    }

    private var worldStatusDrivers: [NewsCategory] {
        let ranked = viewModel.themePressures
            .map { ($0.key.newsCategory, $0.value) }
            .sorted { $0.1 > $1.1 }
            .map(\.0)
        if !ranked.isEmpty {
            return ranked
        }
        if let driver = viewModel.globalDriver?.category {
            return [driver]
        }
        if let strongest = viewModel.strongestCategory {
            return [strongest]
        }
        return [.energy, .geopolitics, .ai]
    }

    private func themeImportance(for theme: ThemeKind) -> Double {
        if let pressure = viewModel.themePressures[theme] {
            return max(0.0, min(1.0, pressure))
        }
        if let cell = viewModel.positionedCells.first(where: { $0.cell.category == theme.newsCategory })?.cell {
            return max(0.0, min(1.0, cell.importance))
        }
        return 0.0
    }

    private func importanceLabel(for value: Double) -> String {
        if value >= 0.75 { return "High" }
        if value >= 0.45 { return "Medium" }
        return "Low"
    }

    private func importanceLabelJa(for value: Double) -> String {
        if value >= 0.75 { return "高" }
        if value >= 0.45 { return "中" }
        return "低"
    }
}

private struct FlexibleSnapshotTags: View {
    let labels: [String]

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            ForEach(chunkedLabels.indices, id: \.self) { rowIndex in
                HStack(spacing: 8) {
                    ForEach(chunkedLabels[rowIndex], id: \.self) { label in
                        Text(label)
                            .font(.system(size: 12, weight: .semibold, design: .rounded))
                            .foregroundStyle(Color.white.opacity(0.92))
                            .padding(.horizontal, 10)
                            .padding(.vertical, 6)
                            .background(
                                Capsule(style: .continuous)
                                    .fill(Color.white.opacity(0.06))
                                    .overlay(
                                        Capsule(style: .continuous)
                                            .stroke(Color.white.opacity(0.16), lineWidth: 0.8)
                                    )
                            )
                    }
                    Spacer(minLength: 0)
                }
            }
        }
    }

    private var chunkedLabels: [[String]] {
        stride(from: 0, to: labels.count, by: 3).map { start in
            Array(labels[start..<min(start + 3, labels.count)])
        }
    }
}

private struct CompanyLayerView: View {
    let theme: ThemeKind?
    let companies: [CompanyNode]
    let highlightedCompanyIDs: Set<String>?
    let causalMarketIDs: Set<MarketKind>
    let flowStrength: Double
    let accentTint: Color?
    let onInfo: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("COMPANY LAYER")
                    .font(.system(size: 11, weight: .semibold, design: .rounded))
                    .tracking(1.4)
                    .foregroundStyle(Color.white.opacity(0.62))
                Spacer()
                Button(action: onInfo) {
                    Image(systemName: "info.circle")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(Color.white.opacity(0.70))
                }
                .buttonStyle(.plain)
                if let theme {
                    Text(theme.newsCategory.localizedTitle)
                        .font(.system(size: 10, weight: .semibold, design: .rounded))
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(
                            Capsule(style: .continuous)
                                .fill(theme.newsCategory.tint.opacity(0.20))
                                .overlay(
                                    Capsule(style: .continuous)
                                        .stroke(theme.newsCategory.tint.opacity(0.56), lineWidth: 0.8)
                                )
                        )
                        .foregroundStyle(Color.white.opacity(0.90))
                }
            }

            if companies.isEmpty {
                Text("テーマを選択すると関連企業が表示されます")
                    .font(.system(size: 12, weight: .medium, design: .rounded))
                    .foregroundStyle(Color.white.opacity(0.54))
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(12)
                    .background(panelBackground)
            } else {
                VStack(alignment: .leading, spacing: 10) {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            ForEach(companies) { company in
                                companyPill(company)
                            }
                        }
                        .padding(.horizontal, 2)
                        .padding(.vertical, 2)
                    }
                    if let theme {
                        CausalMicroFlowView(
                            theme: theme,
                            companies: Array(companies.prefix(3)),
                            markets: Array(causalMarketIDs.prefix(2)),
                            flowStrength: flowStrength
                        )
                        .frame(height: 58)
                        .background(
                            RoundedRectangle(cornerRadius: 8, style: .continuous)
                                .fill(Color.white.opacity(0.02))
                                .overlay(
                                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                                        .stroke(Color.white.opacity(0.12), lineWidth: 0.7)
                                )
                        )
                    }
                }
                .padding(10)
                .background(panelBackground)
            }
        }
    }

    private var panelBackground: some View {
        RoundedRectangle(cornerRadius: 12, style: .continuous)
            .fill(Color.white.opacity(0.03))
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .stroke((accentTint ?? Color.white).opacity(accentTint == nil ? 0.14 : 0.30), lineWidth: 0.8)
            )
    }

    private func companyPill(_ company: CompanyNode) -> some View {
        let isHighlighted = highlightedCompanyIDs?.contains(company.id) ?? false
        let shouldDim = highlightedCompanyIDs != nil && !isHighlighted
        let dimmedOpacity = shouldDim ? 0.25 : 1.0

        return VStack(alignment: .leading, spacing: 4) {
            Text(company.name)
                .font(.system(size: 11, weight: .semibold, design: .rounded))
                .foregroundStyle(Color.white.opacity(0.92))
                .lineLimit(1)

            if let market = company.marketAffinity.first {
                Text(market.rawValue)
                    .font(.system(size: 8, weight: .bold, design: .rounded))
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(
                        Capsule(style: .continuous)
                            .fill(Color.white.opacity(0.11))
                    )
                    .foregroundStyle(Color.white.opacity(0.80))
            }

            Capsule(style: .continuous)
                .fill(company.theme.tint.opacity(0.66))
                .frame(width: max(18, 42 * company.score), height: 3)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
        .frame(minWidth: 124, alignment: .leading)
        .offset(y: isHighlighted ? -1 : 0)
        .scaleEffect(isHighlighted ? 1.05 : 1.0)
        .opacity(dimmedOpacity)
        .background(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(company.theme.tint.opacity(isHighlighted ? 0.22 : 0.14))
                .overlay(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .stroke(company.theme.tint.opacity(isHighlighted ? 0.70 : 0.34), lineWidth: isHighlighted ? 1.2 : 0.8)
                )
        )
        .animation(.easeInOut(duration: 0.3), value: isHighlighted)
        .animation(.easeInOut(duration: 0.3), value: shouldDim)
    }
}

private struct CausalMicroFlowView: View {
    let theme: ThemeKind
    let companies: [CompanyNode]
    let markets: [MarketKind]
    let flowStrength: Double
    @State private var phase: CGFloat = 0

    var body: some View {
        GeometryReader { proxy in
            let themePoint = CGPoint(x: proxy.size.width * 0.14, y: proxy.size.height * 0.50)
            let companyPoint = CGPoint(x: proxy.size.width * 0.48, y: proxy.size.height * 0.50)
            let marketPoint = CGPoint(x: proxy.size.width * 0.84, y: proxy.size.height * 0.50)
            let flowCount = max(1, Int((0.15 + flowStrength * 0.85) * 3))

            ZStack {
                Path { path in
                    path.move(to: themePoint)
                    path.addLine(to: companyPoint)
                    path.addLine(to: marketPoint)
                }
                .stroke(theme.newsCategory.tint.opacity(0.45), lineWidth: 1.2)

                ForEach(0..<flowCount, id: \.self) { idx in
                    let t = ((phase + CGFloat(idx) * 0.26).truncatingRemainder(dividingBy: 1.0))
                    let p: CGPoint = {
                        if t < 0.5 {
                            return interpolate(from: themePoint, to: companyPoint, t: t * 2.0)
                        }
                        return interpolate(from: companyPoint, to: marketPoint, t: (t - 0.5) * 2.0)
                    }()

                    Circle()
                        .fill(Color.white.opacity(0.65))
                        .frame(width: 3.5, height: 3.5)
                        .position(p)
                }

                flowNode(title: theme.newsCategory.localizedTitle, tint: theme.newsCategory.tint.opacity(0.9))
                    .position(themePoint)
                flowNode(title: companies.first?.name ?? "Company", tint: Color.white.opacity(0.85))
                    .position(companyPoint)
                flowNode(title: markets.first?.rawValue ?? "Market", tint: Color.white.opacity(0.88))
                    .position(marketPoint)
            }
            .onAppear {
                withAnimation(.linear(duration: 1.8).repeatForever(autoreverses: false)) {
                    phase = 1.0
                }
            }
        }
    }

    private func interpolate(from: CGPoint, to: CGPoint, t: CGFloat) -> CGPoint {
        CGPoint(x: from.x + (to.x - from.x) * t, y: from.y + (to.y - from.y) * t)
    }

    private func flowNode(title: String, tint: Color) -> some View {
        Text(title)
            .font(.system(size: 9, weight: .semibold, design: .rounded))
            .foregroundStyle(Color.white.opacity(0.9))
            .lineLimit(1)
            .padding(.horizontal, 7)
            .padding(.vertical, 3)
            .background(
                Capsule(style: .continuous)
                    .fill(tint.opacity(0.20))
                    .overlay(
                        Capsule(style: .continuous)
                            .stroke(tint.opacity(0.45), lineWidth: 0.7)
                    )
            )
    }
}

private struct CausalStructureInsightCard: View {
    let theme: ThemeKind
    let companies: [CompanyNode]
    let markets: [MarketKind]
    let riskLabel: String
    let flowStrength: Double

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            insightRow(title: "Driver", values: companies.map(\.name), tint: theme.newsCategory.tint)
            insightRow(title: "Impact", values: markets.map(\.rawValue), tint: Color.white.opacity(0.82))
            insightRow(title: "Risk", values: [riskLabel], tint: Color.orange.opacity(0.82))
            HStack {
                Text("Flow")
                    .font(.system(size: 10, weight: .semibold, design: .rounded))
                    .foregroundStyle(Color.white.opacity(0.60))
                GeometryReader { proxy in
                    Capsule(style: .continuous)
                        .fill(Color.white.opacity(0.10))
                        .overlay(alignment: .leading) {
                            Capsule(style: .continuous)
                                .fill(theme.newsCategory.tint.opacity(0.72))
                                .frame(width: proxy.size.width * max(0.08, flowStrength))
                        }
                }
                .frame(height: 4)
            }
        }
        .padding(12)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(Color.white.opacity(0.03))
                .overlay(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .stroke(theme.newsCategory.tint.opacity(0.38), lineWidth: 0.8)
                )
        )
    }

    private func insightRow(title: String, values: [String], tint: Color) -> some View {
        HStack(alignment: .top, spacing: 8) {
            Text(title)
                .font(.system(size: 10, weight: .semibold, design: .rounded))
                .foregroundStyle(Color.white.opacity(0.60))
                .frame(width: 46, alignment: .leading)
            HStack(spacing: 6) {
                ForEach(Array(values.prefix(2)), id: \.self) { value in
                    Text(value)
                        .font(.system(size: 10, weight: .semibold, design: .rounded))
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(
                            Capsule(style: .continuous)
                                .fill(tint.opacity(0.16))
                                .overlay(
                                    Capsule(style: .continuous)
                                        .stroke(tint.opacity(0.45), lineWidth: 0.7)
                                )
                        )
                        .foregroundStyle(Color.white.opacity(0.86))
                }
            }
            Spacer(minLength: 0)
        }
    }
}

private struct CausalTimelineView: View {
    let theme: ThemeKind
    let events: [TimelineEvent]
    let highlightedEventIDs: Set<UUID>
    let onInfo: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("CAUSAL TIMELINE")
                    .font(.system(size: 11, weight: .semibold, design: .rounded))
                    .tracking(1.4)
                    .foregroundStyle(Color.white.opacity(0.62))
                Spacer()
                Button(action: onInfo) {
                    Image(systemName: "info.circle")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(Color.white.opacity(0.70))
                }
                .buttonStyle(.plain)
                Text(theme.newsCategory.localizedTitle)
                    .font(.system(size: 10, weight: .semibold, design: .rounded))
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(
                        Capsule(style: .continuous)
                            .fill(theme.newsCategory.tint.opacity(0.20))
                            .overlay(
                                Capsule(style: .continuous)
                                    .stroke(theme.newsCategory.tint.opacity(0.56), lineWidth: 0.8)
                            )
                    )
                    .foregroundStyle(Color.white.opacity(0.90))
            }

            VStack(spacing: 8) {
                ForEach(Array(events.enumerated()), id: \.element.id) { index, event in
                    timelineRow(event: event, isLast: index == events.count - 1)
                }
            }
            .padding(10)
            .background(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(Color.white.opacity(0.03))
                    .overlay(
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .stroke(Color.white.opacity(0.14), lineWidth: 0.8)
                    )
            )
        }
    }

    private func timelineRow(event: TimelineEvent, isLast: Bool) -> some View {
        let isHighlighted = highlightedEventIDs.isEmpty || highlightedEventIDs.contains(event.id)
        return HStack(alignment: .top, spacing: 8) {
            VStack(spacing: 2) {
                Circle()
                    .fill(theme.newsCategory.tint.opacity(isHighlighted ? 0.92 : 0.55))
                    .frame(width: 7, height: 7)
                if !isLast {
                    Rectangle()
                        .fill(Color.white.opacity(0.18))
                        .frame(width: 1, height: 24)
                }
            }
            VStack(alignment: .leading, spacing: 3) {
                Text("\(eventTimeLabel(event))  \(event.eventType.labelJa)")
                    .font(.system(size: 10, weight: .bold, design: .rounded))
                    .foregroundStyle(Color.white.opacity(0.68))
                Text(event.title)
                    .font(.system(size: 12, weight: .semibold, design: .rounded))
                    .foregroundStyle(Color.white.opacity(0.92))
                    .lineLimit(2)
                Text(event.subtitle)
                    .font(.system(size: 10, weight: .medium, design: .rounded))
                    .foregroundStyle(Color.white.opacity(0.56))
                    .lineLimit(2)
            }
            Spacer(minLength: 0)
        }
        .opacity(isHighlighted ? 1.0 : 0.78)
    }

    private func timeString(_ date: Date) -> String {
        Self.formatter.string(from: date)
    }

    private func eventTimeLabel(_ event: TimelineEvent) -> String {
        event.title.contains("未反応") ? "--:--" : timeString(event.timestamp)
    }

    private static let formatter: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "HH:mm"
        return f
    }()
}

private struct GlobalDriverView: View {
    let driver: GlobalDriverSnapshot
    let onTap: () -> Void

    var body: some View {
        Button(action: onTap) {
            VStack(alignment: .leading, spacing: 10) {
                HStack(alignment: .firstTextBaseline) {
                    Text("GLOBAL DRIVER")
                        .font(.system(size: 11, weight: .semibold, design: .rounded))
                        .tracking(1.5)
                        .foregroundStyle(Color.white.opacity(0.62))
                    Spacer()
                    Text("updated \(timeString(driver.updatedAt))")
                        .font(.system(size: 10, weight: .medium, design: .rounded))
                        .foregroundStyle(Color.white.opacity(0.52))
                }

                Text(driver.category.localizedTitle)
                    .font(.system(size: 22, weight: .bold, design: .rounded))
                    .foregroundStyle(Color.white.opacity(0.96))

                Text("Impact score: \(driver.scorePercent)")
                    .font(.system(size: 12, weight: .semibold, design: .rounded))
                    .foregroundStyle(driver.category.tint.opacity(0.94))

                VStack(alignment: .leading, spacing: 5) {
                    Text("Top news:")
                        .font(.system(size: 11, weight: .semibold, design: .rounded))
                        .foregroundStyle(Color.white.opacity(0.68))
                    ForEach(Array(driver.topNews.prefix(3)), id: \.id) { news in
                        HStack(alignment: .top, spacing: 6) {
                            Text("-")
                                .foregroundStyle(Color.white.opacity(0.52))
                            Text(news.title)
                                .font(.system(size: 11, weight: .medium, design: .rounded))
                                .foregroundStyle(Color.white.opacity(0.88))
                                .lineLimit(2)
                        }
                    }
                }
            }
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(driver.category.tint.opacity(0.14))
                    .overlay(
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .stroke(driver.category.tint.opacity(0.62), lineWidth: 1.0)
                    )
            )
        }
        .buttonStyle(.plain)
    }

    private func timeString(_ date: Date) -> String {
        Self.formatter.string(from: date)
    }

    private static let formatter: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "HH:mm"
        return f
    }()
}

private enum HelpTopic: String, Identifiable {
    case globalTension
    case globalDriver
    case worldStory
    case shockDetector
    case themePressureMap
    case companyLayer
    case markets
    case marketPulse
    case causalTimeline

    var id: String { rawValue }

    var title: String {
        switch self {
        case .globalTension: return "GLOBAL TENSION"
        case .globalDriver: return "GLOBAL DRIVER"
        case .worldStory: return "WORLD STORY"
        case .shockDetector: return "SHOCK DETECTOR"
        case .themePressureMap: return "THEME PRESSURE MAP"
        case .companyLayer: return "COMPANY LAYER"
        case .markets: return "4 MARKETS"
        case .marketPulse: return "MARKET PULSE"
        case .causalTimeline: return "CAUSAL TIMELINE"
        }
    }

    var description: String {
        switch self {
        case .globalTension:
            return "世界全体の緊張度です。ニュース量、テーマ偏り、市場変動から今日の状態を示します。"
        case .globalDriver:
            return "今日の世界で最も支配的なテーマです。ニュース強度と市場影響で決まります。"
        case .worldStory:
            return "今起きている流れを1〜2行で要約します。ニュース→テーマ→市場の因果を短く読めます。"
        case .shockDetector:
            return "異常な変化点を検出します。ショック時はテーマと影響度を表示し、通常時は安定状態を示します。"
        case .themePressureMap:
            return "ニュース圧力がテーマ勢力図として現れます。テーマをタップすると下部の詳細が切り替わります。"
        case .companyLayer:
            return "選択テーマに関連する代表企業です。テーマが企業へどう波及しているかを確認できます。"
        case .markets:
            return "主要4市場の現在値と反応です。テーマ圧力の結果としてどこに影響が出ているかを見ます。"
        case .marketPulse:
            return "Pulse は市場が受ける局所圧力です。Quiet〜Surging の4段階で反応の強さを示します。"
        case .causalTimeline:
            return "ニュース→テーマ→企業→市場の時間差を表示します。未来時刻は表示せず未反応を明示します。"
        }
    }
}

private struct SectionInfoSheet: View {
    let topic: HelpTopic

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(topic.title)
                .font(.system(size: 16, weight: .bold, design: .rounded))
                .foregroundStyle(Color.white.opacity(0.96))
            Text(topic.description)
                .font(.system(size: 13, weight: .medium, design: .rounded))
                .foregroundStyle(Color.white.opacity(0.88))
            Spacer(minLength: 0)
        }
        .padding(18)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(
            LinearGradient(
                colors: [Color(red: 0.04, green: 0.06, blue: 0.10), Color(red: 0.02, green: 0.03, blue: 0.07)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            .ignoresSafeArea()
        )
    }
}

private struct HelpCenterView: View {
    let onReplayOnboarding: () -> Void

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    helpBlock("このアプリについて", "ニュース→テーマ→企業→市場の因果構造を一画面で理解するためのツールです。")
                    helpBlock("今日の世界の見方", "上部の GLOBAL TENSION / GLOBAL DRIVER / WORLD STORY で世界全体を短時間で把握します。")
                    helpBlock("テーマの見方", "THEME PRESSURE MAP で勢力図を確認し、テーマをタップして詳細へ入ります。")
                    helpBlock("企業と市場の見方", "下部で関連企業・4市場反応・Market Pulse を見て、波及先を確認します。")
                    helpBlock("Timeline の見方", "ニュース→テーマ→企業→市場の順に、時間差でどのように伝わったかを追います。")
                    helpBlock("データソース", "News: NHK RSS / Markets: API。更新時刻はヘッダー右下に表示します。")
                    Button("オンボーディングを再表示") { onReplayOnboarding() }
                        .font(.system(size: 13, weight: .semibold, design: .rounded))
                        .foregroundStyle(Color.white.opacity(0.92))
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                        .background(
                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                .fill(Color.white.opacity(0.08))
                        )
                }
                .padding(16)
            }
            .background(
                LinearGradient(
                    colors: [Color(red: 0.03, green: 0.05, blue: 0.09), Color(red: 0.02, green: 0.03, blue: 0.06)],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
                .ignoresSafeArea()
            )
            .navigationTitle("Help")
            .navigationBarTitleDisplayMode(.inline)
        }
    }

    private func helpBlock(_ title: String, _ body: String) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title)
                .font(.system(size: 14, weight: .bold, design: .rounded))
                .foregroundStyle(Color.white.opacity(0.94))
            Text(body)
                .font(.system(size: 12, weight: .medium, design: .rounded))
                .foregroundStyle(Color.white.opacity(0.80))
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(Color.white.opacity(0.04))
                .overlay(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .stroke(Color.white.opacity(0.14), lineWidth: 0.8)
                )
        )
    }
}

private struct OnboardingFlowView: View {
    let onSkip: () -> Void
    let onFinish: () -> Void
    @State private var page = 0

    private let slides: [(String, String)] = [
        ("ResonaCausalBoard とは", "世界ニュースがどのテーマに影響し、企業や市場へ波及するかを一画面で理解するツールです。"),
        ("THEME PRESSURE MAP", "ニュース圧力でテーマ勢力が変化します。テーマをタップすると詳細レイヤーに切り替わります。"),
        ("企業・市場・Timeline", "選択テーマに関連する企業、市場反応、因果の時間差を順に確認できます。"),
        ("使い方", "まず上部サマリーで世界を把握し、次にテーマをタップして深掘りしてください。")
    ]

    var body: some View {
        ZStack {
            LinearGradient(
                colors: [Color(red: 0.03, green: 0.05, blue: 0.09), Color(red: 0.02, green: 0.03, blue: 0.06)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            .ignoresSafeArea()

            VStack(spacing: 20) {
                HStack {
                    Button("スキップ", action: onSkip)
                        .font(.system(size: 13, weight: .semibold, design: .rounded))
                        .foregroundStyle(Color.white.opacity(0.74))
                    Spacer()
                }
                .padding(.horizontal, 20)

                TabView(selection: $page) {
                    ForEach(slides.indices, id: \.self) { idx in
                        VStack(spacing: 12) {
                            Text(slides[idx].0)
                                .font(.system(size: 24, weight: .bold, design: .rounded))
                                .foregroundStyle(Color.white.opacity(0.95))
                                .multilineTextAlignment(.center)
                            Text(slides[idx].1)
                                .font(.system(size: 14, weight: .medium, design: .rounded))
                                .foregroundStyle(Color.white.opacity(0.84))
                                .multilineTextAlignment(.center)
                                .lineLimit(4)
                                .padding(.horizontal, 26)
                        }
                        .tag(idx)
                    }
                }
                .tabViewStyle(.page(indexDisplayMode: .always))

                Button(page == slides.count - 1 ? "始める" : "次へ") {
                    if page == slides.count - 1 {
                        onFinish()
                    } else {
                        withAnimation(.easeInOut(duration: 0.25)) {
                            page += 1
                        }
                    }
                }
                .font(.system(size: 14, weight: .semibold, design: .rounded))
                .foregroundStyle(Color.white.opacity(0.95))
                .padding(.horizontal, 18)
                .padding(.vertical, 10)
                .background(
                    Capsule(style: .continuous)
                        .fill(Color.white.opacity(0.12))
                        .overlay(
                            Capsule(style: .continuous)
                                .stroke(Color.white.opacity(0.26), lineWidth: 0.8)
                        )
                )
                .padding(.bottom, 26)
            }
        }
    }
}

private struct InternationalMacroView: View {
    let snapshot: RegionMacroSnapshot
    @Binding var selectedRegion: MacroRegion

    var body: some View {
        ScrollView(.vertical, showsIndicators: false) {
            VStack(alignment: .leading, spacing: 18) {
                regionSelector
                regionHeader
                regionSummary
                regionThemePressure
                keyCompanies
                marketExposure
                macroTimeline
                relatedNews
            }
            .padding(.bottom, 24)
        }
    }

    private var regionSelector: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 10) {
                ForEach(MacroRegion.allCases) { region in
                    Button {
                        selectedRegion = region
                    } label: {
                        Text(region.localizedTitle)
                            .font(.system(size: 11, weight: .semibold, design: .rounded))
                            .padding(.horizontal, 14)
                            .padding(.vertical, 8)
                            .lineLimit(1)
                            .background(
                                Capsule(style: .continuous)
                                    .fill(selectedRegion == region ? Color.accentColor.opacity(0.2) : Color.white.opacity(0.05))
                                    .overlay(
                                        Capsule(style: .continuous)
                                            .stroke(Color.white.opacity(selectedRegion == region ? 0.38 : 0.16), lineWidth: 0.8)
                                    )
                            )
                            .foregroundStyle(Color.white.opacity(selectedRegion == region ? 0.94 : 0.70))
                    }
                    .buttonStyle(.plain)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.horizontal, 16)
    }

    private var regionHeader: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("国際マクロビュー")
                .font(.system(size: 11, weight: .semibold, design: .rounded))
                .tracking(1.4)
                .foregroundStyle(Color.white.opacity(0.66))
            HStack {
                Text("\(snapshot.region.localizedTitle)マクロビュー")
                    .font(.system(size: 19, weight: .bold, design: .rounded))
                    .foregroundStyle(Color.white.opacity(0.94))
                    .lineLimit(1)
                Spacer(minLength: 0)
                Text(snapshot.statusLabel)
                    .font(.system(size: 11, weight: .semibold, design: .rounded))
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(
                        Capsule(style: .continuous)
                            .fill(Color.white.opacity(0.11))
                            .overlay(
                                Capsule(style: .continuous)
                                    .stroke(Color.white.opacity(0.24), lineWidth: 0.8)
                            )
                    )
                    .foregroundStyle(Color.white.opacity(0.90))
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 14)
        .background(panelBackground)
    }

    private var regionSummary: some View {
        VStack(alignment: .leading, spacing: 8) {
            sectionTitle("地域サマリー")
            Text(snapshot.summary)
                .font(.system(size: 12, weight: .medium, design: .rounded))
                .foregroundStyle(Color.white.opacity(0.88))
                .lineSpacing(2)
                .lineLimit(2)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 14)
        .background(panelBackground)
    }

    private var regionThemePressure: some View {
        VStack(alignment: .leading, spacing: 10) {
            sectionTitle("地域テーマ圧力")
            LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)], spacing: 12) {
                ForEach(snapshot.themePressures.prefix(6)) { item in
                    VStack(alignment: .leading, spacing: 0) {
                        Text(item.theme.newsCategory.localizedTitle)
                            .font(.system(size: 11, weight: .semibold, design: .rounded))
                            .foregroundStyle(Color.white.opacity(0.90))
                            .lineLimit(1)
                        Spacer().frame(height: 6)
                        Text("圧力 \(Int((item.pressure * 100).rounded()))")
                            .font(.system(size: 10, weight: .medium, design: .rounded))
                            .foregroundStyle(Color.white.opacity(0.62))
                        Spacer().frame(height: 8)
                        HStack(spacing: 4) {
                            ForEach(item.relatedMarkets.prefix(2), id: \.self) { market in
                                Text(market.rawValue)
                                    .font(.system(size: 8, weight: .bold, design: .rounded))
                                    .padding(.horizontal, 5)
                                    .padding(.vertical, 2)
                                    .background(
                                        Capsule(style: .continuous)
                                            .fill(Color.white.opacity(0.10))
                                    )
                                    .foregroundStyle(Color.white.opacity(0.80))
                            }
                        }
                        Spacer(minLength: 0)
                    }
                    .padding(12)
                    .frame(minHeight: 88, alignment: .topLeading)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .fill(item.theme.newsCategory.tint.opacity(0.16))
                            .overlay(
                                RoundedRectangle(cornerRadius: 10, style: .continuous)
                                    .stroke(item.theme.newsCategory.tint.opacity(0.38), lineWidth: 0.8)
                            )
                            .shadow(color: .black.opacity(0.25), radius: 6, x: 0, y: 3)
                    )
                }
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 14)
        .background(panelBackground)
    }

    private var keyCompanies: some View {
        VStack(alignment: .leading, spacing: 10) {
            sectionTitle("主要企業")
            LazyVGrid(
                columns: [
                    GridItem(.flexible(), spacing: 12),
                    GridItem(.flexible(), spacing: 12)
                ],
                spacing: 12
            ) {
                ForEach(snapshot.keyCompanies.prefix(6), id: \.self) { name in
                    VStack(alignment: .leading, spacing: 3) {
                        Text(name)
                            .font(.headline)
                            .foregroundStyle(Color.white.opacity(0.90))
                            .lineLimit(2)
                        Text(companyTag(name))
                            .font(.caption)
                            .foregroundStyle(Color.white.opacity(0.70))
                            .lineLimit(1)
                    }
                    .padding(.vertical, 12)
                    .padding(.horizontal, 14)
                    .frame(minHeight: 72, alignment: .topLeading)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .fill(Color.white.opacity(0.08))
                            .overlay(
                                RoundedRectangle(cornerRadius: 10, style: .continuous)
                                    .stroke(Color.white.opacity(0.18), lineWidth: 0.8)
                            )
                            .shadow(color: .black.opacity(0.25), radius: 6, x: 0, y: 3)
                    )
                }
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 14)
        .background(panelBackground)
    }

    private var marketExposure: some View {
        VStack(alignment: .leading, spacing: 10) {
            sectionTitle("市場への影響")
            ForEach(snapshot.marketExposure.prefix(4)) { exposure in
                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Text(exposure.market.rawValue)
                            .font(.system(size: 11, weight: .semibold, design: .rounded))
                            .foregroundStyle(Color.white.opacity(0.90))
                        Spacer(minLength: 0)
                        Text("\(Int((exposure.impact * 100).rounded()))")
                            .font(.system(size: 10, weight: .semibold, design: .rounded))
                            .foregroundStyle(Color.white.opacity(0.64))
                    }
                    GeometryReader { proxy in
                        ZStack(alignment: .leading) {
                            RoundedRectangle(cornerRadius: 5, style: .continuous)
                                .fill(Color.white.opacity(0.08))
                            RoundedRectangle(cornerRadius: 5, style: .continuous)
                                .fill(Color.white.opacity(0.30))
                                .frame(width: proxy.size.width * exposure.impact)
                        }
                    }
                    .frame(height: 10)
                    Text(exposure.direction)
                        .font(.system(size: 10, weight: .medium, design: .rounded))
                        .foregroundStyle(Color.white.opacity(0.58))
                        .lineLimit(2)
                }
                .padding(.vertical, 2)
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 14)
        .background(panelBackground)
    }

    private var macroTimeline: some View {
        VStack(alignment: .leading, spacing: 10) {
            sectionTitle("マクロタイムライン")
            VStack(spacing: 10) {
                ForEach(Array(snapshot.timeline.enumerated()), id: \.element.id) { index, event in
                    HStack(alignment: .top, spacing: 8) {
                        VStack(spacing: 2) {
                            Circle()
                                .fill(Color.white.opacity(0.80))
                                .frame(width: 6, height: 6)
                            if index < snapshot.timeline.count - 1 {
                                Rectangle()
                                    .fill(Color.white.opacity(0.20))
                                    .frame(width: 1, height: 18)
                            }
                        }
                        VStack(alignment: .leading, spacing: 2) {
                            Text("\(timeString(event.timestamp))  \(event.eventType.labelJa)")
                                .font(.system(size: 10, weight: .bold, design: .rounded))
                                .foregroundStyle(Color.white.opacity(0.66))
                            Text(event.title)
                                .font(.system(size: 11, weight: .semibold, design: .rounded))
                                .foregroundStyle(Color.white.opacity(0.90))
                                .lineLimit(2)
                            Text(event.subtitle)
                                .font(.system(size: 10, weight: .medium, design: .rounded))
                                .foregroundStyle(Color.white.opacity(0.58))
                                .lineLimit(2)
                        }
                        Spacer(minLength: 0)
                    }
                    .padding(.vertical, 1)
                }
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 14)
        .background(panelBackground)
    }

    private var relatedNews: some View {
        VStack(alignment: .leading, spacing: 10) {
            sectionTitle("関連ニュース")
            ForEach(snapshot.relatedNews.prefix(5), id: \.id) { news in
                if let url = news.url {
                    Link(destination: url) {
                        newsRow(news)
                    }
                    .buttonStyle(.plain)
                } else {
                    newsRow(news)
                }
            }
            if snapshot.relatedNews.isEmpty {
                Text("地域ニュースは準備中です")
                    .font(.system(size: 11, weight: .medium, design: .rounded))
                    .foregroundStyle(Color.white.opacity(0.54))
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 14)
        .background(panelBackground)
    }

    private func newsRow(_ news: NewsItem) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(news.title)
                .font(.system(size: 11, weight: .semibold, design: .rounded))
                .foregroundStyle(Color.white.opacity(0.90))
                .lineLimit(2)
            Text("\(news.source) / \(timeString(news.publishedAt))")
                .font(.system(size: 10, weight: .medium, design: .rounded))
                .foregroundStyle(Color.white.opacity(0.58))
                .lineLimit(1)
        }
        .padding(.vertical, 6)
        .padding(.horizontal, 8)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .fill(Color.white.opacity(0.05))
        )
    }

    private func companyTag(_ name: String) -> String {
        let lower = name.lowercased()
        if lower.contains("nvidia") || lower.contains("tsmc") || lower.contains("asml") || lower.contains("smic") || lower.contains("tokyo electron") {
            return "半導体"
        }
        if lower.contains("toyota") || lower.contains("byd") || lower.contains("tesla") || lower.contains("fast retailing") {
            return "消費・自動車"
        }
        if lower.contains("jpmorgan") || lower.contains("mufj") || lower.contains("bank") {
            return "金融"
        }
        if lower.contains("shell") || lower.contains("exxon") || lower.contains("aramco") || lower.contains("adnoc") || lower.contains("qatar") {
            return "エネルギー"
        }
        return "主要企業"
    }

    private func sectionTitle(_ text: String) -> some View {
        Text(text)
            .font(.subheadline)
            .fontWeight(.semibold)
            .tracking(1.2)
            .foregroundStyle(Color.white.opacity(0.85))
            .padding(.bottom, 6)
    }

    private var panelBackground: some View {
        RoundedRectangle(cornerRadius: 12, style: .continuous)
            .fill(Color.white.opacity(0.03))
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .stroke(Color.white.opacity(0.14), lineWidth: 0.8)
            )
            .shadow(color: .black.opacity(0.25), radius: 6, x: 0, y: 3)
    }

    private func timeString(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "HH:mm"
        return formatter.string(from: date)
    }
}

private struct CausalForecastSnapshot {
    let news: String
    let theme: ThemeKind
    let macro: String
    let market: MarketKind
    let marketStep: String
    let impact: String
}

private struct CapitalFlowSnapshot {
    let theme: ThemeKind
    let companies: [CompanyNode]
    let market: MarketKind
}

private struct ShockRadarSnapshot {
    let score: Double
    let label: String

    var scorePercent: Int {
        Int((min(1.0, max(0.0, score)) * 100).rounded())
    }
}

private struct MacroIntelligenceView: View {
    let isUnlocked: Bool
    let forecast: CausalForecastSnapshot
    let capitalFlow: CapitalFlowSnapshot
    let shockRadar: ShockRadarSnapshot
    let premiumInsights: [InsightItem]
    let onUnlock: () -> Void
    let onSelectTheme: (ThemeKind) -> Void

    var body: some View {
        ScrollView(.vertical, showsIndicators: false) {
            VStack(alignment: .leading, spacing: 14) {
                header
                if isUnlocked {
                    causalForecastCard
                    premiumInsightCards
                    capitalFlowCard
                    shockRadarCard
                } else {
                    paywallCard
                }
            }
            .padding(.top, 8)
            .padding(.bottom, 24)
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("MACRO INTELLIGENCE")
                .font(.system(size: 12, weight: .semibold, design: .rounded))
                .tracking(1.5)
                .foregroundStyle(Color.white.opacity(0.72))
            Text("Future signals and capital structure")
                .font(.system(size: 14, weight: .semibold, design: .rounded))
                .foregroundStyle(Color.white.opacity(0.92))
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(cardBackground)
    }

    private var paywallCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Unlock Macro Intelligence")
                .font(.system(size: 18, weight: .bold, design: .rounded))
                .foregroundStyle(Color.white.opacity(0.95))
            Text("CAUSAL FORECAST / CAPITAL FLOW / SHOCK RADAR で、ニュースの先にある構造変化を可視化します。")
                .font(.system(size: 13, weight: .medium, design: .rounded))
                .foregroundStyle(Color.white.opacity(0.78))
            Button(action: onUnlock) {
                Text("Unlock Macro Intelligence")
                    .font(.system(size: 13, weight: .semibold, design: .rounded))
                    .foregroundStyle(Color.white.opacity(0.96))
                    .padding(.horizontal, 14)
                    .padding(.vertical, 9)
                    .background(
                        Capsule(style: .continuous)
                            .fill(Color.white.opacity(0.14))
                            .overlay(
                                Capsule(style: .continuous)
                                    .stroke(Color.white.opacity(0.30), lineWidth: 0.8)
                            )
                    )
            }
            .buttonStyle(.plain)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(cardBackground)
    }

    private var causalForecastCard: some View {
        Button {
            onSelectTheme(forecast.theme)
        } label: {
            VStack(alignment: .leading, spacing: 10) {
                sectionTitle("CAUSAL FORECAST")
                forecastStep("NEWS", forecast.news, tint: .white.opacity(0.90))
                arrowRow
                forecastStep("THEME", forecast.theme.newsCategory.localizedTitle, tint: forecast.theme.newsCategory.tint.opacity(0.94))
                arrowRow
                forecastStep("MACRO", forecast.macro, tint: .white.opacity(0.88))
                arrowRow
                forecastStep("MARKET", forecast.market.rawValue, tint: .white.opacity(0.92))
                arrowRow
                forecastStep("MARKET IMPACT", forecast.impact, tint: Color.orange.opacity(0.94))
            }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(cardBackground)
        }
        .buttonStyle(.plain)
    }

    private var premiumInsightCards: some View {
        VStack(alignment: .leading, spacing: 10) {
            sectionTitle("INSIGHT")
            ForEach(premiumInsights.prefix(3)) { item in
                VStack(alignment: .leading, spacing: 5) {
                    Text(item.title)
                        .font(.system(size: 11, weight: .semibold, design: .rounded))
                        .tracking(1.1)
                        .foregroundStyle(Color.white.opacity(0.70))
                    Text(item.body)
                        .font(.system(size: 13, weight: .medium, design: .rounded))
                        .foregroundStyle(Color.white.opacity(0.90))
                        .lineSpacing(2)
                        .lineLimit(4)
                }
                .padding(12)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .fill(Color.white.opacity(0.03))
                        .overlay(
                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                .stroke(item.relatedTheme?.newsCategory.tint.opacity(0.36) ?? Color.white.opacity(0.16), lineWidth: 0.8)
                        )
                )
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(cardBackground)
    }

    private var capitalFlowCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            sectionTitle("CAPITAL FLOW")
            Text("THEME → COMPANY → MARKET")
                .font(.system(size: 11, weight: .semibold, design: .rounded))
                .foregroundStyle(Color.white.opacity(0.62))
            CapitalFlowGraphView(snapshot: capitalFlow)
                .frame(height: 190)
                .background(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .fill(Color.white.opacity(0.03))
                        .overlay(
                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                .stroke(Color.white.opacity(0.12), lineWidth: 0.8)
                        )
                )
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(cardBackground)
    }

    private var shockRadarCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            sectionTitle("SHOCK RADAR")
            HStack(spacing: 16) {
                ShockRadarGauge(score: shockRadar.score)
                    .frame(width: 120, height: 120)

                VStack(alignment: .leading, spacing: 6) {
                    Text("GLOBAL SHOCK RISK")
                        .font(.system(size: 11, weight: .semibold, design: .rounded))
                        .foregroundStyle(Color.white.opacity(0.65))
                    Text("\(shockRadar.scorePercent)%")
                        .font(.system(size: 28, weight: .bold, design: .rounded))
                        .foregroundStyle(Color.white.opacity(0.94))
                    Text(shockRadar.label)
                        .font(.system(size: 12, weight: .semibold, design: .rounded))
                        .foregroundStyle(Color.white.opacity(0.76))
                }
                Spacer(minLength: 0)
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(cardBackground)
    }

    private func forecastStep(_ title: String, _ value: String, tint: Color) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title)
                .font(.system(size: 10, weight: .semibold, design: .rounded))
                .foregroundStyle(Color.white.opacity(0.58))
            Text(value)
                .font(.system(size: 13, weight: .semibold, design: .rounded))
                .foregroundStyle(tint)
                .lineLimit(2)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var arrowRow: some View {
        HStack {
            Image(systemName: "arrow.down")
                .font(.system(size: 10, weight: .semibold))
                .foregroundStyle(Color.white.opacity(0.42))
            Spacer(minLength: 0)
        }
    }

    private func sectionTitle(_ text: String) -> some View {
        Text(text)
            .font(.system(size: 12, weight: .semibold, design: .rounded))
            .tracking(1.2)
            .foregroundStyle(Color.white.opacity(0.76))
    }

    private var cardBackground: some View {
        RoundedRectangle(cornerRadius: 14, style: .continuous)
            .fill(Color.white.opacity(0.04))
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .stroke(Color.white.opacity(0.16), lineWidth: 0.8)
            )
            .shadow(color: .black.opacity(0.24), radius: 8, x: 0, y: 4)
    }
}

private struct CapitalFlowGraphView: View {
    let snapshot: CapitalFlowSnapshot
    @State private var phase: CGFloat = 0

    var body: some View {
        GeometryReader { proxy in
            let width = proxy.size.width
            let height = proxy.size.height
            let themePoint = CGPoint(x: width * 0.18, y: height * 0.48)
            let marketPoint = CGPoint(x: width * 0.84, y: height * 0.48)
            let companyPoints: [CGPoint] = {
                let nodes = max(1, min(3, snapshot.companies.count))
                return (0..<nodes).map { idx in
                    let baseY = height * 0.28
                    let gap = nodes == 1 ? 0.0 : (height * 0.44) / CGFloat(nodes - 1)
                    return CGPoint(x: width * 0.50, y: baseY + CGFloat(idx) * gap)
                }
            }()

            ZStack {
                flowLines(theme: themePoint, companies: companyPoints, market: marketPoint)
                flowParticles(theme: themePoint, companies: companyPoints, market: marketPoint)

                node(title: snapshot.theme.newsCategory.localizedTitle, point: themePoint, tint: snapshot.theme.newsCategory.tint)
                ForEach(Array(snapshot.companies.prefix(3).enumerated()), id: \.offset) { idx, company in
                    node(title: company.name, point: companyPoints[idx], tint: .white.opacity(0.80), compact: true)
                }
                node(title: snapshot.market.rawValue, point: marketPoint, tint: .white.opacity(0.90))
            }
            .onAppear {
                withAnimation(.linear(duration: 2.8).repeatForever(autoreverses: false)) {
                    phase = 1.0
                }
            }
        }
    }

    private func flowLines(theme: CGPoint, companies: [CGPoint], market: CGPoint) -> some View {
        Canvas { context, _ in
            for company in companies {
                var path = Path()
                path.move(to: theme)
                path.addLine(to: company)
                context.stroke(path, with: .color(Color.white.opacity(0.22)), lineWidth: 1)

                var path2 = Path()
                path2.move(to: company)
                path2.addLine(to: market)
                context.stroke(path2, with: .color(Color.white.opacity(0.20)), lineWidth: 1)
            }
        }
    }

    private func flowParticles(theme: CGPoint, companies: [CGPoint], market: CGPoint) -> some View {
        Canvas { context, _ in
            for (idx, company) in companies.enumerated() {
                let localPhase = (phase + CGFloat(idx) * 0.22).truncatingRemainder(dividingBy: 1)
                let a = interpolate(from: theme, to: company, t: localPhase)
                let b = interpolate(from: company, to: market, t: localPhase)

                context.fill(
                    Path(ellipseIn: CGRect(x: a.x - 2, y: a.y - 2, width: 4, height: 4)),
                    with: .color(Color.white.opacity(0.55))
                )
                context.fill(
                    Path(ellipseIn: CGRect(x: b.x - 2, y: b.y - 2, width: 4, height: 4)),
                    with: .color(Color.white.opacity(0.48))
                )
            }
        }
        .allowsHitTesting(false)
    }

    private func interpolate(from: CGPoint, to: CGPoint, t: CGFloat) -> CGPoint {
        CGPoint(
            x: from.x + (to.x - from.x) * t,
            y: from.y + (to.y - from.y) * t
        )
    }

    private func node(title: String, point: CGPoint, tint: Color, compact: Bool = false) -> some View {
        Text(title)
            .font(.system(size: compact ? 10 : 11, weight: .semibold, design: .rounded))
            .foregroundStyle(Color.white.opacity(0.92))
            .lineLimit(1)
            .padding(.horizontal, compact ? 8 : 10)
            .padding(.vertical, compact ? 5 : 6)
            .background(
                Capsule(style: .continuous)
                    .fill(tint.opacity(0.24))
                    .overlay(
                        Capsule(style: .continuous)
                            .stroke(tint.opacity(0.52), lineWidth: 0.8)
                    )
            )
            .position(point)
    }
}

private struct ShockRadarGauge: View {
    let score: Double

    var body: some View {
        let clamped = min(1.0, max(0.0, score))
        ZStack {
            Circle()
                .stroke(Color.white.opacity(0.14), lineWidth: 10)
            Circle()
                .trim(from: 0, to: clamped)
                .stroke(
                    AngularGradient(
                        colors: [
                            Color.green.opacity(0.82),
                            Color.orange.opacity(0.82),
                            Color.red.opacity(0.82)
                        ],
                        center: .center
                    ),
                    style: StrokeStyle(lineWidth: 10, lineCap: .round)
                )
                .rotationEffect(.degrees(-90))
            Text("\(Int((clamped * 100).rounded()))")
                .font(.system(size: 24, weight: .bold, design: .rounded))
                .foregroundStyle(Color.white.opacity(0.94))
        }
        .animation(.easeInOut(duration: 0.45), value: clamped)
    }
}

private struct DashboardWorldImpactMapView: View {
    let selectedTheme: ThemeKind?
    let focusedTheme: ThemeKind?
    let chain: CausalChain?
    let strongestNews: NewsItem?
    let companies: [CompanyNode]
    let highlightedMarket: MarketKind?

    private var resolvedTheme: ThemeKind? {
        selectedTheme ?? focusedTheme ?? chain.map { ThemeKind(category: $0.category) }
    }

    private var themeRegions: [GeoRegionNode] {
        guard let resolvedTheme else { return [] }
        return GeoMapper.regions(for: resolvedTheme.newsCategory)
    }

    private var newsRegions: [GeoRegionNode] {
        GeoMapper.regions(forNewsTitle: strongestNews?.title ?? "", fallback: resolvedTheme?.newsCategory)
    }

    private var displayedCompanies: [CompanyNode] {
        Array(companies.prefix(5))
    }

    private var displayedMarkets: [MarketKind] {
        if let chain, !chain.markets.isEmpty {
            return chain.markets
        }
        if let highlightedMarket {
            return [highlightedMarket]
        }
        return MarketKind.allCases
    }

    private var dominantPathText: String {
        let region = (newsRegions.first ?? themeRegions.first)?.label ?? "Global"
        let theme = resolvedTheme?.newsCategory.localizedTitle ?? "テーマ"
        let company = displayedCompanies.first?.name ?? "代表企業"
        let market = displayedMarkets.first?.rawValue ?? "Market"
        return "\(region) → \(theme) → \(company) → \(market)"
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("WORLD IMPACT MAP")
                .font(.system(size: 12, weight: .semibold, design: .rounded))
                .tracking(1.6)
                .foregroundStyle(Color.white.opacity(0.70))

            Text("Today's dominant path: \(dominantPathText)")
                .font(.system(size: 12, weight: .medium, design: .rounded))
                .foregroundStyle(Color.white.opacity(0.88))
                .lineLimit(2)

            GeometryReader { proxy in
                ZStack {
                    mapBackground
                    mapGrid(in: proxy.size)
                    continentLayer(in: proxy.size)
                    mapRegionLabels(in: proxy.size)
                    themeLayer(in: proxy.size)
                    newsLayer(in: proxy.size)
                    companyLayer(in: proxy.size)
                    marketLayer(in: proxy.size)
                }
            }
            .padding(8)
            .background(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .fill(Color.white.opacity(0.03))
                    .overlay(
                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                            .stroke(Color.white.opacity(0.14), lineWidth: 0.8)
                    )
            )

            mapLegend
        }
    }

    private var mapBackground: some View {
        RoundedRectangle(cornerRadius: 12, style: .continuous)
            .fill(
                LinearGradient(
                    colors: [
                        Color(red: 0.03, green: 0.07, blue: 0.13),
                        Color(red: 0.02, green: 0.04, blue: 0.09)
                    ],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
            )
    }

    private func mapGrid(in size: CGSize) -> some View {
        Path { path in
            let horizontal: [CGFloat] = [0.24, 0.38, 0.52, 0.66]
            let vertical: [CGFloat] = [0.18, 0.34, 0.50, 0.66, 0.82]

            for y in horizontal {
                path.move(to: CGPoint(x: 0, y: size.height * y))
                path.addLine(to: CGPoint(x: size.width, y: size.height * y))
            }
            for x in vertical {
                path.move(to: CGPoint(x: size.width * x, y: 0))
                path.addLine(to: CGPoint(x: size.width * x, y: size.height))
            }
        }
        .stroke(Color.white.opacity(0.05), lineWidth: 0.7)
    }

    private func continentLayer(in size: CGSize) -> some View {
        ZStack {
            ForEach(GeoMapper.continentPolygons) { continent in
                continentPath(points: continent.points, in: size)
                    .fill(
                        LinearGradient(
                            colors: [
                                Color(red: 0.28, green: 0.31, blue: 0.36).opacity(0.55),
                                Color(red: 0.22, green: 0.25, blue: 0.31).opacity(0.42)
                            ],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .overlay(
                        continentPath(points: continent.points, in: size)
                            .stroke(Color.white.opacity(0.14), lineWidth: 0.8)
                    )
            }

            ForEach(Array(GeoMapper.borderLines.enumerated()), id: \.offset) { _, segment in
                Path { path in
                    guard let first = segment.first else { return }
                    path.move(to: CGPoint(x: size.width * first.x, y: size.height * first.y))
                    for point in segment.dropFirst() {
                        path.addLine(to: CGPoint(x: size.width * point.x, y: size.height * point.y))
                    }
                }
                .stroke(Color.white.opacity(0.08), lineWidth: 0.6)
            }
        }
    }

    private func continentPath(points: [CGPoint], in size: CGSize) -> Path {
        Path { path in
            guard let first = points.first else { return }
            path.move(to: CGPoint(x: size.width * first.x, y: size.height * first.y))
            for point in points.dropFirst() {
                path.addLine(to: CGPoint(x: size.width * point.x, y: size.height * point.y))
            }
            path.closeSubpath()
        }
    }

    private func mapRegionLabels(in size: CGSize) -> some View {
        ZStack {
            ForEach(GeoMapper.mapLabels, id: \.title) { label in
                Text(label.title)
                    .font(.system(size: 8, weight: .medium, design: .rounded))
                    .foregroundStyle(Color.white.opacity(0.38))
                    .position(x: size.width * label.point.x, y: size.height * label.point.y)
            }
        }
    }

    private func themeLayer(in size: CGSize) -> some View {
        ZStack {
            let tint = resolvedTheme?.newsCategory.tint ?? Color.white.opacity(0.55)
            ForEach(themeRegions) { region in
                Circle()
                    .stroke(tint.opacity(0.65), lineWidth: 1.0)
                    .background(
                        Circle()
                            .fill(tint.opacity(0.16))
                    )
                    .frame(width: 30, height: 30)
                    .position(x: size.width * region.point.x, y: size.height * region.point.y)
            }
        }
    }

    private func newsLayer(in size: CGSize) -> some View {
        ZStack {
            ForEach(Array(newsRegions.prefix(2).enumerated()), id: \.offset) { index, region in
                Circle()
                    .fill(Color.white.opacity(index == 0 ? 0.90 : 0.62))
                    .frame(width: index == 0 ? 8 : 6, height: index == 0 ? 8 : 6)
                    .position(x: size.width * region.point.x, y: size.height * region.point.y)
                    .shadow(color: Color.white.opacity(0.26), radius: index == 0 ? 6 : 3)
            }
        }
    }

    private func companyLayer(in size: CGSize) -> some View {
        ZStack {
            ForEach(Array(displayedCompanies.prefix(5).enumerated()), id: \.element.id) { idx, company in
                let region = GeoMapper.region(forCompany: company.name)
                let x = size.width * region.point.x
                let y = size.height * region.point.y + CGFloat((idx % 2) * 16 - 8)
                companyChip(name: company.name, tint: company.theme.tint)
                    .position(x: x, y: y)
            }
        }
    }

    private func marketLayer(in size: CGSize) -> some View {
        ZStack {
            if displayedMarkets.contains(.usdjpy) {
                let us = GeoMapper.marketPoint(for: .sp500)
                let jp = GeoMapper.marketPoint(for: .nikkei)
                Path { path in
                    path.move(to: CGPoint(x: size.width * us.x, y: size.height * us.y))
                    path.addLine(to: CGPoint(x: size.width * jp.x, y: size.height * jp.y))
                }
                .stroke(Color.white.opacity(0.24), style: StrokeStyle(lineWidth: 1, dash: [4, 4]))
            }

            ForEach(displayedMarkets, id: \.self) { market in
                let point = GeoMapper.marketPoint(for: market)
                let isFocused = highlightedMarket == market
                VStack(spacing: 2) {
                    RoundedRectangle(cornerRadius: 3, style: .continuous)
                        .fill(Color.white.opacity(isFocused ? 0.90 : 0.66))
                        .frame(width: isFocused ? 9 : 7, height: isFocused ? 9 : 7)
                    Text(market.rawValue)
                        .font(.system(size: 8, weight: .bold, design: .rounded))
                        .foregroundStyle(Color.white.opacity(0.82))
                }
                .position(x: size.width * point.x, y: size.height * point.y)
            }
        }
    }

    private func companyChip(name: String, tint: Color) -> some View {
        Text(name)
            .font(.system(size: 8, weight: .semibold, design: .rounded))
            .lineLimit(1)
            .padding(.horizontal, 6)
            .padding(.vertical, 3)
            .background(
                Capsule(style: .continuous)
                    .fill(tint.opacity(0.20))
                    .overlay(
                        Capsule(style: .continuous)
                            .stroke(tint.opacity(0.50), lineWidth: 0.7)
                    )
            )
            .foregroundStyle(Color.white.opacity(0.88))
    }

    private var mapLegend: some View {
        HStack(spacing: 10) {
            legendItem(color: .white.opacity(0.86), text: "News")
            legendItem(color: (resolvedTheme?.newsCategory.tint ?? .white).opacity(0.80), text: "Theme")
            legendItem(color: .white.opacity(0.72), text: "Company")
            legendItem(color: .white.opacity(0.64), text: "Market")
            Spacer(minLength: 0)
        }
        .font(.system(size: 10, weight: .medium, design: .rounded))
        .foregroundStyle(Color.white.opacity(0.58))
    }

    private func legendItem(color: Color, text: String) -> some View {
        HStack(spacing: 5) {
            Circle()
                .fill(color)
                .frame(width: 6, height: 6)
            Text(text)
        }
    }
}

private struct GeoRegionNode: Identifiable, Hashable {
    let id: String
    let label: String
    let point: CGPoint
}

private struct ContinentPolygon: Identifiable {
    let id: String
    let points: [CGPoint]
}

private struct MapLabelNode {
    let title: String
    let point: CGPoint
}

private enum GeoMapper {
    static let usWest = GeoRegionNode(id: "us-west", label: "US West", point: CGPoint(x: 0.17, y: 0.36))
    static let usEast = GeoRegionNode(id: "us-east", label: "US East", point: CGPoint(x: 0.25, y: 0.38))
    static let europe = GeoRegionNode(id: "europe", label: "Europe", point: CGPoint(x: 0.49, y: 0.34))
    static let easternEurope = GeoRegionNode(id: "east-europe", label: "Eastern Europe", point: CGPoint(x: 0.56, y: 0.33))
    static let middleEast = GeoRegionNode(id: "middle-east", label: "Middle East", point: CGPoint(x: 0.58, y: 0.44))
    static let russia = GeoRegionNode(id: "russia", label: "Russia", point: CGPoint(x: 0.65, y: 0.24))
    static let china = GeoRegionNode(id: "china", label: "China", point: CGPoint(x: 0.73, y: 0.40))
    static let korea = GeoRegionNode(id: "korea", label: "Korea", point: CGPoint(x: 0.78, y: 0.37))
    static let japan = GeoRegionNode(id: "japan", label: "Japan", point: CGPoint(x: 0.83, y: 0.40))
    static let taiwan = GeoRegionNode(id: "taiwan", label: "Taiwan", point: CGPoint(x: 0.77, y: 0.44))

    static let continentPolygons: [ContinentPolygon] = [
        .init(
            id: "north-america",
            points: [
                CGPoint(x: 0.06, y: 0.22), CGPoint(x: 0.12, y: 0.15), CGPoint(x: 0.20, y: 0.14),
                CGPoint(x: 0.27, y: 0.18), CGPoint(x: 0.30, y: 0.25), CGPoint(x: 0.28, y: 0.31),
                CGPoint(x: 0.23, y: 0.35), CGPoint(x: 0.17, y: 0.38), CGPoint(x: 0.10, y: 0.34),
                CGPoint(x: 0.07, y: 0.28)
            ]
        ),
        .init(
            id: "south-america",
            points: [
                CGPoint(x: 0.24, y: 0.42), CGPoint(x: 0.28, y: 0.47), CGPoint(x: 0.30, y: 0.56),
                CGPoint(x: 0.29, y: 0.65), CGPoint(x: 0.26, y: 0.74), CGPoint(x: 0.23, y: 0.78),
                CGPoint(x: 0.20, y: 0.73), CGPoint(x: 0.21, y: 0.63), CGPoint(x: 0.22, y: 0.52)
            ]
        ),
        .init(
            id: "europe",
            points: [
                CGPoint(x: 0.43, y: 0.21), CGPoint(x: 0.47, y: 0.19), CGPoint(x: 0.52, y: 0.21),
                CGPoint(x: 0.54, y: 0.25), CGPoint(x: 0.52, y: 0.29), CGPoint(x: 0.47, y: 0.30),
                CGPoint(x: 0.44, y: 0.27)
            ]
        ),
        .init(
            id: "africa",
            points: [
                CGPoint(x: 0.47, y: 0.33), CGPoint(x: 0.53, y: 0.34), CGPoint(x: 0.57, y: 0.40),
                CGPoint(x: 0.57, y: 0.50), CGPoint(x: 0.54, y: 0.61), CGPoint(x: 0.49, y: 0.66),
                CGPoint(x: 0.45, y: 0.61), CGPoint(x: 0.44, y: 0.49), CGPoint(x: 0.45, y: 0.40)
            ]
        ),
        .init(
            id: "asia",
            points: [
                CGPoint(x: 0.55, y: 0.20), CGPoint(x: 0.63, y: 0.18), CGPoint(x: 0.72, y: 0.19),
                CGPoint(x: 0.82, y: 0.23), CGPoint(x: 0.90, y: 0.28), CGPoint(x: 0.92, y: 0.36),
                CGPoint(x: 0.88, y: 0.43), CGPoint(x: 0.81, y: 0.47), CGPoint(x: 0.74, y: 0.46),
                CGPoint(x: 0.69, y: 0.42), CGPoint(x: 0.63, y: 0.40), CGPoint(x: 0.58, y: 0.35),
                CGPoint(x: 0.55, y: 0.28)
            ]
        ),
        .init(
            id: "australia",
            points: [
                CGPoint(x: 0.80, y: 0.66), CGPoint(x: 0.87, y: 0.67), CGPoint(x: 0.92, y: 0.71),
                CGPoint(x: 0.91, y: 0.76), CGPoint(x: 0.85, y: 0.79), CGPoint(x: 0.79, y: 0.75),
                CGPoint(x: 0.78, y: 0.70)
            ]
        )
    ]

    static let borderLines: [[CGPoint]] = [
        [CGPoint(x: 0.18, y: 0.17), CGPoint(x: 0.19, y: 0.33)],
        [CGPoint(x: 0.49, y: 0.22), CGPoint(x: 0.52, y: 0.28)],
        [CGPoint(x: 0.71, y: 0.22), CGPoint(x: 0.72, y: 0.43)],
        [CGPoint(x: 0.61, y: 0.28), CGPoint(x: 0.82, y: 0.30)],
        [CGPoint(x: 0.49, y: 0.39), CGPoint(x: 0.55, y: 0.55)],
        [CGPoint(x: 0.83, y: 0.69), CGPoint(x: 0.90, y: 0.74)]
    ]

    static let mapLabels: [MapLabelNode] = [
        .init(title: "US", point: CGPoint(x: 0.20, y: 0.24)),
        .init(title: "Europe", point: CGPoint(x: 0.49, y: 0.22)),
        .init(title: "Middle East", point: CGPoint(x: 0.60, y: 0.42)),
        .init(title: "China", point: CGPoint(x: 0.74, y: 0.35)),
        .init(title: "Japan", point: CGPoint(x: 0.84, y: 0.42))
    ]

    static func regions(for category: NewsCategory) -> [GeoRegionNode] {
        switch category {
        case .ai:
            return [usWest, usEast, japan]
        case .semiconductor:
            return [taiwan, korea, usWest]
        case .finance:
            return [usEast, japan, europe]
        case .geopolitics:
            return [middleEast, easternEurope]
        case .energy:
            return [middleEast, usEast, russia]
        case .consumer:
            return [usEast, china, japan]
        case .realEstate:
            return [china, usEast, japan]
        case .pharma:
            return [usEast, europe, japan]
        case .ev:
            return [china, usWest, japan]
        case .spaceDefense:
            return [usEast, europe, japan]
        }
    }

    static func regions(forNewsTitle title: String, fallback: NewsCategory?) -> [GeoRegionNode] {
        let lower = title.lowercased()
        if lower.contains("中東") || lower.contains("iran") || lower.contains("israel") || lower.contains("middle east") {
            return [middleEast]
        }
        if lower.contains("台湾") || lower.contains("tsmc") || lower.contains("taiwan") {
            return [taiwan]
        }
        if lower.contains("中国") || lower.contains("china") {
            return [china]
        }
        if lower.contains("日本") || lower.contains("tokyo") || lower.contains("japan") {
            return [japan]
        }
        if lower.contains("欧州") || lower.contains("eu") || lower.contains("europe") || lower.contains("uk") {
            return [europe]
        }
        if lower.contains("ロシア") || lower.contains("ウクライナ") || lower.contains("russia") || lower.contains("ukraine") {
            return [easternEurope]
        }
        if lower.contains("米国") || lower.contains("us") || lower.contains("washington") || lower.contains("silicon") {
            return [usWest]
        }
        if let fallback {
            return regions(for: fallback)
        }
        return [usWest]
    }

    static func region(forCompany name: String) -> GeoRegionNode {
        let lower = name.lowercased()
        if lower.contains("tsmc") { return taiwan }
        if lower.contains("samsung") { return korea }
        if lower.contains("asml") { return europe }
        if lower.contains("toyota") || lower.contains("mitsubishi") || lower.contains("tokyo electron") || lower.contains("eneos") || lower.contains("takeda") || lower.contains("mizuho") || lower.contains("nomura") || lower.contains("sbi") || lower.contains("seven") || lower.contains("hulic") || lower.contains("tokyu") || lower.contains("open house") || lower.contains("chugai") || lower.contains("ihi") {
            return japan
        }
        if lower.contains("bp") || lower.contains("shell") || lower.contains("bae") {
            return europe
        }
        if lower.contains("saudi aramco") {
            return middleEast
        }
        if lower.contains("byd") || lower.contains("nio") || lower.contains("xpeng") || lower.contains("catl") {
            return china
        }
        return usEast
    }

    static func marketPoint(for market: MarketKind) -> CGPoint {
        switch market {
        case .nikkei, .topix:
            return japan.point
        case .sp500:
            return usEast.point
        case .usdjpy:
            return CGPoint(x: 0.54, y: 0.33)
        }
    }
}
