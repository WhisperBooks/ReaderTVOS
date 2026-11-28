// ReaderTVOS - epubunum's reader for the Apple TV.

import SwiftUI
import UIKit

/// The app: starts the debug log, looks for BookManager, shows the library,
/// logs when it goes to the background and comes back.
@main
struct ReaderTVOSApp: App {
    /// Active, inactive or in the background.
    @Environment(\.scenePhase) private var scenePhase

    /// Starts the debug log before anything else, then looks for BookManager.
    init() {
        DebugLog.shared.start(header: ReaderTVOSApp.logHeader())
        LinkModel.shared.start()
    }

    /// The one window: the library.
    var body: some Scene {
        WindowGroup {
            ContentView()
        }
        .onChange(of: scenePhase) { _, phase in
            switch phase {
            case .active:
                debugLog("app: active")
            case .inactive:
                debugLog("app: inactive")
            case .background:
                debugLog("app: in the background")
                LinkModel.shared.appLeft()
                BookModel.shared.appLeft()
            @unknown default:
                debugLog("app: another state")
            }
        }
    }

    /// The log's first lines, as Epubunum's readers write them: the second
    /// line is "Version: 0.0.N", the third "Build:" (when the app was built).
    /// - Returns: the lines.
    static func logHeader() -> [String] {
        let device = UIDevice.current
        var lines: [String] = []
        lines.append("ReaderTVOS - epubunum's reader for the Apple TV - started " +
            ISO8601DateFormatter().string(from: Date()))
        lines.append("Version: " + Version.text)
        lines.append("Build: " + buildTime())
        lines.append("Device: " + machineName() + " (" + device.model + "), " +
            device.systemName + " " + device.systemVersion)
        lines.append("Bundle: " + (Bundle.main.bundleIdentifier ?? "?"))
        lines.append("Storage: " + freeSpaceText())
        lines.append("Log: Library/Caches/EpubUnum/EpubReader-debug.log (the run before as .old)")
        return lines
    }

    /// When the app's program file was made: the build's time.
    /// - Returns: the time, or "not known".
    static func buildTime() -> String {
        guard let url = Bundle.main.executableURL,
              let values = try? url.resourceValues(forKeys: [.contentModificationDateKey]),
              let date = values.contentModificationDate else {
            return "not known"
        }
        return ISO8601DateFormatter().string(from: date)
    }

    /// The hardware's name ("AppleTV6,2" is the Apple TV 4K of 2017).
    /// - Returns: the name.
    static func machineName() -> String {
        var info = utsname()
        uname(&info)
        let name = withUnsafeBytes(of: &info.machine) { raw in
            String(decoding: raw.prefix { $0 != 0 }, as: UTF8.self)
        }
        return name.isEmpty ? "unknown" : name
    }

    /// The free space where the books will be kept (Caches), and the
    /// disk's size. tvOS gives only this figure: the one that counts space
    /// the system could purge (volumeAvailableCapacityForImportantUsage) is
    /// not on tvOS.
    /// - Returns: "N.NN GB free of N.NN GB", or why not known.
    static func freeSpaceText() -> String {
        guard let caches = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first else {
            return "no Caches folder"
        }
        guard let values = try? caches.resourceValues(forKeys: [.volumeAvailableCapacityKey, .volumeTotalCapacityKey]),
              let free = values.volumeAvailableCapacity else {
            return "free space not known"
        }
        var text = String(format: "%.2f GB free", Double(free) / 1_000_000_000)
        if let total = values.volumeTotalCapacity {
            text += String(format: " of %.2f GB", Double(total) / 1_000_000_000)
        }
        return text
    }
}
