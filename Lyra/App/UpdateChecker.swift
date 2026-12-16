import AppKit
import Foundation

/// Checks GitHub Releases for a newer Lyra version and reports the result.
/// (Sparkle-grade silent auto-update needs a signing key and an appcast;
/// this checker covers the "is there a new version?" half honestly and
/// opens the release page for the download.)
enum UpdateChecker {

    struct Release {
        let version: String
        let pageURL: URL
    }

    /// Fetches the latest release; returns it only if newer than the
    /// running version. Returns nil when up to date or on any error
    /// (callers distinguish via `check` below when they need to).
    static func fetchLatestRelease() async -> Release? {
        guard let url = URL(string: "https://api.github.com/repos/VivekGitNinja/Lyra/releases/latest") else {
            return nil
        }
        var request = URLRequest(url: url)
        request.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
        request.setValue("Lyra/\(SettingsStore.version)", forHTTPHeaderField: "User-Agent")
        do {
            let (data, response) = try await URLSession.shared.data(for: request)
            guard let http = response as? HTTPURLResponse, http.statusCode == 200 else { return nil }
            guard let json = try JSONSerialization.jsonObject(with: data) as? [String: Any],
                  let tag = json["tag_name"] as? String,
                  let page = json["html_url"] as? String,
                  let pageURL = URL(string: page) else { return nil }
            let version = tag.hasPrefix("v") ? String(tag.dropFirst()) : tag
            return Release(version: version, pageURL: pageURL)
        } catch {
            return nil
        }
    }

    /// True when `candidate` is a newer dotted version than `current`.
    static func isNewer(_ candidate: String, than current: String) -> Bool {
        let c = candidate.split(separator: ".").map { Int($0) ?? 0 }
        let v = current.split(separator: ".").map { Int($0) ?? 0 }
        for i in 0 ..< max(c.count, v.count) {
            let ci = i < c.count ? c[i] : 0
            let vi = i < v.count ? v[i] : 0
            if ci != vi { return ci > vi }
        }
        return false
    }

    /// Full check with a user-facing alert. Safe to call from UI actions.
    @MainActor
    static func checkAndNotify() {
        Task {
            let release = await fetchLatestRelease()
            let alert = NSAlert()
            if let release = release, isNewer(release.version, than: SettingsStore.version) {
                alert.messageText = "Lyra \(release.version) is available"
                alert.informativeText = "You are running Lyra \(SettingsStore.version). Download the new version from GitHub Releases."
                alert.addButton(withTitle: "Open Download Page")
                alert.addButton(withTitle: "Later")
                if alert.runModal() == .alertFirstButtonReturn {
                    NSWorkspace.shared.open(release.pageURL)
                }
            } else if release != nil {
                alert.messageText = "Lyra is up to date"
                alert.informativeText = "You are running the latest version (\(SettingsStore.version))."
                alert.addButton(withTitle: "OK")
                alert.runModal()
            } else {
                alert.messageText = "Could not check for updates"
                alert.informativeText = "GitHub could not be reached. You can check manually on the releases page."
                alert.addButton(withTitle: "Open Releases Page")
                alert.addButton(withTitle: "Cancel")
                if alert.runModal() == .alertFirstButtonReturn,
                   let url = URL(string: "https://github.com/VivekGitNinja/Lyra/releases") {
                    NSWorkspace.shared.open(url)
                }
            }
        }
    }
}
