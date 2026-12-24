import AppKit
import Combine
import Sparkle

/// The signed appcast is the single source of truth. Sparkle handles version selection,
/// EdDSA validation, extraction, installation and relaunch; no downloaded shell scripts.
@MainActor
final class AppUpdateManager: NSObject, ObservableObject, SPUUpdaterDelegate, SPUStandardUserDriverDelegate {
    @Published private(set) var availableVersion: String?
    @Published private(set) var statusText = "尚未检查更新"
    @Published private(set) var automaticallyChecks = false
    @Published private(set) var isConfigured = false

    private var controller: SPUStandardUpdaterController?
    private var autoObservation: NSKeyValueObservation?

    static var currentVersion: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "开发版"
    }
    static var isLab: Bool {
        #if TOKEN_MASTER_UPDATE_LAB
        Bundle.main.object(forInfoDictionaryKey: "TokenMasterUpdateLab") as? Bool == true
        #else
        false
        #endif
    }
    static var settingsTitle: String {
        #if TOKEN_MASTER_UPDATE_LAB
        return isLab ? "软件更新（隔离测试 · 演示额度）" : "软件更新"
        #else
        return "软件更新"
        #endif
    }
    private static func isAllowedFeed(_ url: URL) -> Bool {
        #if TOKEN_MASTER_UPDATE_LAB
        return isLab && url.scheme == "http" && url.host == "127.0.0.1" && url.port != nil
        #else
        return url.absoluteString == "https://raw.githubusercontent.com/SkyyyyLiu/token-master/main/updates/appcast.xml"
        #endif
    }
    nonisolated var supportsGentleScheduledUpdateReminders: Bool { true }

    func start() {
        guard controller == nil else { return }
        guard let feed = Bundle.main.object(forInfoDictionaryKey: "SUFeedURL") as? String,
              let url = URL(string: feed),
              Self.isAllowedFeed(url),
              let key = Bundle.main.object(forInfoDictionaryKey: "SUPublicEDKey") as? String,
              Data(base64Encoded: key)?.count == 32 else {
            statusText = "更新源未配置"
            return
        }

        let updaterController = SPUStandardUpdaterController(startingUpdater: false,
                                                            updaterDelegate: self,
                                                            userDriverDelegate: self)
        controller = updaterController
        updaterController.startUpdater()
        isConfigured = true
        let updater = updaterController.updater
        automaticallyChecks = updater.automaticallyChecksForUpdates
        autoObservation = updater.observe(\.automaticallyChecksForUpdates, options: [.new]) { [weak self] _, change in
            let enabled = change.newValue
            Task { @MainActor in
                if let enabled { self?.automaticallyChecks = enabled }
            }
        }

        if let last = updater.lastUpdateCheckDate {
            statusText = "上次检查 " + TimeFormatters.relativeUpdated(last, now: Date())
        }
        // Sparkle owns the hourly scheduling. Don't launch parallel timers or query every quota poll.
        if updater.automaticallyChecksForUpdates &&
            (updater.lastUpdateCheckDate.map { Date().timeIntervalSince($0) >= 3600 } ?? true) {
            updater.checkForUpdatesInBackground()
        }
    }

    func setAutomaticallyChecks(_ value: Bool) {
        guard let updater = controller?.updater else { return }
        updater.automaticallyChecksForUpdates = value
        automaticallyChecks = value
    }

    func checkForUpdates() {
        guard let controller, controller.updater.canCheckForUpdates else { return }
        statusText = "正在检查更新…"
        controller.checkForUpdates(nil)  // Real user action; Sparkle presents the signed update and install/restart UI.
    }

    func updater(_ updater: SPUUpdater, didFindValidUpdate item: SUAppcastItem) {
        availableVersion = item.displayVersionString
        statusText = "发现新版本 v" + item.displayVersionString
        #if TOKEN_MASTER_UPDATE_LAB
        if Self.isLab { NSLog("TokenMaster UpdateLab: available %@, build %@", item.displayVersionString, item.versionString) }
        #endif
    }

    func updaterDidNotFindUpdate(_ updater: SPUUpdater, error: Error) {
        availableVersion = nil
        statusText = "当前没有可安装的新版本"
    }

    func updater(_ updater: SPUUpdater, didFinishUpdateCycleFor updateCheck: SPUUpdateCheck, error: Error?) {
        // The standard user driver shows full details to a user who initiated the check.
        // In the quiet panel don't claim an update if verification or network failed.
        if let error {
            availableVersion = nil
            let e = error as NSError
            // Sparkle encodes "no update available" as SUNoUpdateError (1001) as well.
            statusText = (e.domain == SUSparkleErrorDomain && e.code == 1001)
                ? "当前没有可安装的新版本" : "检查或更新未完成，请重试"
            #if TOKEN_MASTER_UPDATE_LAB
            if Self.isLab { NSLog("TokenMaster UpdateLab: cycle error %@", String(describing: error)) }
            #endif
        } else if availableVersion == nil {
            statusText = "检查完成"
        }
    }

    // Quiet monitoring app: display a small badge, never steal focus for scheduled updates.
    nonisolated func standardUserDriverShouldHandleShowingScheduledUpdate(_ update: SUAppcastItem,
                                                              andInImmediateFocus immediateFocus: Bool) -> Bool {
        false
    }
    nonisolated func standardUserDriverWillHandleShowingUpdate(_ handleShowingUpdate: Bool,
                                                   forUpdate update: SUAppcastItem,
                                                   state: SPUUserUpdateState) {
        let version = update.displayVersionString
        Task { @MainActor [weak self] in
            self?.availableVersion = version
            self?.statusText = "发现新版本 v" + version
        }
    }
    nonisolated func standardUserDriverWillFinishUpdateSession() {
        Task { @MainActor [weak self] in self?.availableVersion = nil }
    }
}
