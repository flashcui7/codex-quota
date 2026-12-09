import Foundation

public enum QuotaProvider: String, CaseIterable, Codable, Equatable, Hashable, Identifiable, Sendable {
    case codex
    case antigravity

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .codex: "Codex"
        case .antigravity: "Antigravity"
        }
    }

    public var panelTitle: String {
        switch self {
        case .codex: "Codex 额度"
        case .antigravity: "Antigravity 额度"
        }
    }
}

public enum MenuBarDisplayMode: String, CaseIterable, Codable, Equatable, Sendable {
    case singleSlot
    case dualSlot
}

public enum WatchedAppBundleIdentifiers {
    public static let codex = "com.openai.codex"
    public static let antigravity = "com.google.antigravity"
    public static let all: Set<String> = [codex, antigravity]
}

public enum QuotaProviderPresentationPolicy {
    public static func initialSelectedProvider(
        saved: QuotaProvider?,
        codexRunning: Bool,
        antigravityRunning: Bool
    ) -> QuotaProvider {
        if codexRunning && !antigravityRunning {
            return .codex
        }
        if antigravityRunning && !codexRunning {
            return .antigravity
        }
        return saved ?? .codex
    }

    public static func resolvedSingleSlotProvider(
        selected: QuotaProvider,
        codexRunning: Bool,
        antigravityRunning: Bool
    ) -> QuotaProvider {
        _ = (codexRunning, antigravityRunning)
        return selected
    }

    public static func providerAfterAppLaunch(
        launchedBundleID: String,
        current: QuotaProvider,
        codexRunning: Bool,
        antigravityRunning: Bool
    ) -> QuotaProvider {
        if launchedBundleID == WatchedAppBundleIdentifiers.codex && !antigravityRunning {
            return .codex
        }
        if launchedBundleID == WatchedAppBundleIdentifiers.antigravity && !codexRunning {
            return .antigravity
        }
        return current
    }

    public static func providerAfterAppTermination(
        current: QuotaProvider,
        codexRunning: Bool,
        antigravityRunning: Bool
    ) -> QuotaProvider {
        if current == .codex && !codexRunning && antigravityRunning {
            return .antigravity
        }
        if current == .antigravity && !antigravityRunning && codexRunning {
            return .codex
        }
        return current
    }

    public static func showsCodexSlot(
        showsMenuBar: Bool,
        displayMode: MenuBarDisplayMode,
        codexRunning: Bool,
        antigravityRunning: Bool
    ) -> Bool {
        guard showsMenuBar else { return false }
        switch displayMode {
        case .singleSlot:
            return true
        case .dualSlot:
            return codexRunning || !antigravityRunning
        }
    }

    public static func showsAntigravitySlot(
        showsMenuBar: Bool,
        displayMode: MenuBarDisplayMode,
        antigravityRunning: Bool
    ) -> Bool {
        guard showsMenuBar else { return false }
        switch displayMode {
        case .singleSlot:
            return false
        case .dualSlot:
            return antigravityRunning
        }
    }
}
