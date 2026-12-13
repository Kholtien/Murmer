// DictusCore/Sources/DictusCore/AppGroup.swift
import Foundation
#if os(macOS)
import Security
#endif

public enum AppGroup {
    /// The App Group this project declares in its entitlements files.
    public static let baseIdentifier = "group.au.milliard.murmer"

    /// The App Group this process is actually in.
    ///
    /// WHY NOT ALWAYS `baseIdentifier` (Murmer fork): a sideloading tool such as
    /// SideStore or AltStore re-signs the app with the user's own free team and renames
    /// every App Group it registers by appending that team's ID
    /// (`group.au.milliard.murmer.ABCDE12345`). The app and the keyboard extension are
    /// both renamed the same way, so they still share a group, but a hard-coded
    /// identifier no longer names it and every shared read comes back empty.
    ///
    /// So on iOS the group is read from the provisioning profile embedded in this
    /// bundle (the app's, or the extension's own), and `baseIdentifier` is the
    /// fallback when there is no profile or nothing in it matches.
    public static let identifier: String = {
        #if os(iOS)
        if let url = Bundle.main.url(forResource: "embedded", withExtension: "mobileprovision"),
           let data = try? Data(contentsOf: url),
           let resolved = groupIdentifier(inProvisioningProfile: data, base: baseIdentifier) {
            return resolved
        }
        #endif
        return baseIdentifier
    }()

    /// The App Group in a provisioning profile that is `base` or `base` plus a suffix
    /// (the shortest such one), or nil.
    ///
    /// A `.mobileprovision` file is a signed CMS envelope around an XML property list,
    /// so the plist is cut out between `<?xml` and `</plist>` rather than decoded.
    public static func groupIdentifier(inProvisioningProfile data: Data, base: String) -> String? {
        guard let start = data.range(of: Data("<?xml".utf8)),
              let end = data.range(of: Data("</plist>".utf8), in: start.lowerBound..<data.endIndex)
        else { return nil }
        let plistData = data.subdata(in: start.lowerBound..<end.upperBound)
        guard let plist = try? PropertyListSerialization.propertyList(
                from: plistData, options: [], format: nil) as? [String: Any],
              let entitlements = plist["Entitlements"] as? [String: Any],
              let groups = entitlements["com.apple.security.application-groups"] as? [String]
        else { return nil }
        if groups.contains(base) { return base }
        return groups.filter { $0.hasPrefix(base + ".") }.min { $0.count < $1.count }
    }

    /// Shared UserDefaults for cross-process data.
    /// Force-unwrap justified: if this fails, the App Group entitlement
    /// is misconfigured and the app cannot function.
    public static var defaults: UserDefaults {
        guard let defaults = UserDefaults(suiteName: identifier) else {
            fatalError("App Group '\(identifier)' not configured. Check entitlements.")
        }
        return defaults
    }

    /// Shared file container URL for larger data (audio, models metadata).
    ///
    /// WHY `nil` on a Mac without the entitlement: iOS already answers `nil` to a
    /// process that is not in the group, but macOS hands back the path anyway, to
    /// a folder it then guards for the app that owns it. The only Mac processes
    /// running this code are the `swift test` host and `polish-harness`, and their
    /// every `open()` in there is held on an authorization prompt that, under a
    /// host with no Full Disk Access, never resolves: the test run hangs instead of
    /// failing. Answering `nil` makes them take the path every store already has
    /// for "no container".
    public static var containerURL: URL? {
        #if os(macOS)
        guard isEntitledToGroup else { return nil }
        #endif
        return FileManager.default.containerURL(
            forSecurityApplicationGroupIdentifier: identifier
        )
    }

    #if os(macOS)
    /// Whether this process's signature lists the Dictus App Group.
    private static let isEntitledToGroup: Bool = {
        guard let task = SecTaskCreateFromSelf(nil),
              let value = SecTaskCopyValueForEntitlement(
                task, "com.apple.security.application-groups" as CFString, nil
              ),
              let groups = value as? [String] else { return false }
        return groups.contains(identifier)
    }()
    #endif
}
