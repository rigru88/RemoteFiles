import Foundation

enum FileProviderProfileStore {
    /// The app group identifier the app is signed with in a normal build.
    private static let signedAppGroupIdentifier = "group.com.oexi.RemoteFiles"

    private static let resolutionLock = NSLock()
    private static var cachedAppGroupIdentifier: String?

    /// The app group identifier to use at runtime.
    ///
    /// Sideloading tools (AltStore, SideStore) re-sign the app with a renamed
    /// app group and record the groups they actually granted in the
    /// `ALTAppGroups` Info.plist entry; a File Provider extension's group is
    /// also remapped through `NSExtensionFileProviderDocumentGroup`. Reading
    /// those back keeps the shared container reachable after re-signing,
    /// while a normally signed build resolves to the group it was signed
    /// with.
    static var appGroupIdentifier: String {
        resolutionLock.lock()
        defer { resolutionLock.unlock() }
        if let cachedAppGroupIdentifier {
            return cachedAppGroupIdentifier
        }
        let resolved = resolveAppGroupIdentifier()
        cachedAppGroupIdentifier = resolved
        return resolved
    }

    private static func resolveAppGroupIdentifier() -> String {
        let fileManager = FileManager.default
        for candidate in appGroupCandidates() {
            if fileManager.containerURL(forSecurityApplicationGroupIdentifier: candidate) != nil {
                return candidate
            }
        }
        return signedAppGroupIdentifier
    }

    /// Candidate app group identifiers in priority order, before the
    /// container check, so tests can verify the ordering.
    static func appGroupCandidates(infoDictionary: [String: Any]? = Bundle.main.infoDictionary) -> [String] {
        var candidates: [String] = []
        if let groups = infoDictionary?["ALTAppGroups"] as? [String] {
            let renamed = groups
                .filter { $0.contains(signedAppGroupIdentifier) }
                .sorted { $0.count < $1.count }
            candidates.append(contentsOf: renamed)
        }
        if let attributes = (infoDictionary?["NSExtension"] as? [String: Any])?["NSExtensionAttributes"] as? [String: Any],
           let documentGroup = attributes["NSExtensionFileProviderDocumentGroup"] as? String {
            candidates.append(documentGroup)
        }
        candidates.append(signedAppGroupIdentifier)
        var seen = Set<String>()
        return candidates.filter { seen.insert($0).inserted }
    }

    static func load(profileID: UUID) -> ConnectionProfile? {
        guard let data = try? Data(contentsOf: fileURL(profileID: profileID)) else { return nil }
        return try? JSONDecoder().decode(ConnectionProfile.self, from: data)
    }

    static func save(_ profile: ConnectionProfile) throws {
        let data = try JSONEncoder().encode(profile)
        try data.write(to: fileURL(profileID: profile.id), options: .atomic)
    }

    static func remove(profileID: UUID) {
        try? FileManager.default.removeItem(at: fileURL(profileID: profileID))
    }

    static func retainOnly(_ profileIDs: Set<UUID>) {
        guard let directory = try? directoryURL() else { return }
        let urls = (try? FileManager.default.contentsOfDirectory(at: directory, includingPropertiesForKeys: nil)) ?? []
        for url in urls where url.pathExtension == "json" {
            let name = url.deletingPathExtension().lastPathComponent
            if let id = UUID(uuidString: name), !profileIDs.contains(id) {
                try? FileManager.default.removeItem(at: url)
            }
        }
    }

    private static func fileURL(profileID: UUID) -> URL {
        let directory = (try? directoryURL())
            ?? FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
        return directory.appendingPathComponent(profileID.uuidString).appendingPathExtension("json")
    }

    private static func directoryURL() throws -> URL {
        let fileManager = FileManager.default
        guard let container = fileManager.containerURL(forSecurityApplicationGroupIdentifier: appGroupIdentifier) else {
            throw CocoaError(.fileNoSuchFile)
        }
        let directory = container.appendingPathComponent("FileProviderProfiles", isDirectory: true)
        try fileManager.createDirectory(at: directory, withIntermediateDirectories: true)
        return directory
    }
}
