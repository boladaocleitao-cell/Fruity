import SwiftUI
import ZIPFoundation

final class DrumKitStore: ObservableObject {
    struct Kit: Identifiable, Hashable {
        let id: String      // nome da pasta
        let url: URL
        let count: Int
    }

    static let audioExtensions: Set<String> = ["wav", "aif", "aiff", "mp3", "m4a", "caf", "flac"]
    static let defaultPadNames: [String] =
        ["Kick", "Snare", "Clap", "Hat", "Open hat", "Tom 1", "Tom 2", "Rim"] + (9...16).map { "Pad \($0)" }

    @Published var kits: [Kit] = []
    @Published var selected: String?
    @Published var padNames: [String] = DrumKitStore.defaultPadNames
    @Published var message: String?

    weak var engine: AudioEngine?

    /// Pasta Documents/DrumKits — aparece no app Arquivos (Neste iPhone › Batida).
    static var root: URL {
        let url = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("DrumKits", isDirectory: true)
        try? FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }

    init() {
        selected = UserDefaults.standard.string(forKey: "selectedKit")
        refresh()
    }

    func attach(_ engine: AudioEngine) {
        self.engine = engine
        if let name = selected, let kit = kits.first(where: { $0.id == name }) {
            apply(kit)
        } else {
            apply(nil)
        }
    }

    // MARK: Listagem

    func refresh() {
        let fm = FileManager.default
        let items = (try? fm.contentsOfDirectory(
            at: Self.root, includingPropertiesForKeys: [.isDirectoryKey], options: [.skipsHiddenFiles]
        )) ?? []
        var result: [Kit] = []
        for u in items {
            let isDir = (try? u.resourceValues(forKeys: [.isDirectoryKey]).isDirectory) ?? false
            guard isDir else { continue }
            result.append(Kit(id: u.lastPathComponent, url: u, count: samples(in: u).count))
        }
        kits = result.sorted { $0.id.localizedCaseInsensitiveCompare($1.id) == .orderedAscending }
    }

    func samples(in folder: URL) -> [URL] {
        guard let en = FileManager.default.enumerator(
            at: folder, includingPropertiesForKeys: nil, options: [.skipsHiddenFiles]
        ) else { return [] }
        var files: [URL] = []
        for case let u as URL in en {
            if u.path.contains("__MACOSX") { continue }
            if Self.audioExtensions.contains(u.pathExtension.lowercased()) { files.append(u) }
        }
        return Self.ordered(files)
    }

    /// Organiza os sons para que kick, snare, clap, hat... caiam nos primeiros pads.
    static func ordered(_ files: [URL]) -> [URL] {
        func name(_ u: URL) -> String { u.deletingPathExtension().lastPathComponent.lowercased() }
        var remaining = files.sorted {
            $0.lastPathComponent.localizedStandardCompare($1.lastPathComponent) == .orderedAscending
        }
        let groups: [(String) -> Bool] = [
            { $0.contains("kick") || $0.contains("bd") },
            { $0.contains("snare") || $0.contains("sd") },
            { $0.contains("clap") },
            { ($0.contains("hat") || $0.contains("hh")) && !$0.contains("open") },
            { $0.contains("open") },
            { $0.contains("tom") },
            { $0.contains("rim") },
            { $0.contains("perc") },
            { $0.contains("shaker") },
            { $0.contains("crash") || $0.contains("ride") }
        ]
        var picked: [URL] = []
        for matches in groups {
            if let idx = remaining.firstIndex(where: { matches(name($0)) }) {
                picked.append(remaining.remove(at: idx))
            }
        }
        return picked + remaining
    }

    // MARK: Seleção

    func apply(_ kit: Kit?) {
        selected = kit?.id
        UserDefaults.standard.set(kit?.id, forKey: "selectedKit")
        if let kit = kit {
            let urls = Array(samples(in: kit.url).prefix(16))
            padNames = (0..<16).map { i in
                i < urls.count ? urls[i].deletingPathExtension().lastPathComponent : "—"
            }
            engine?.loadKit(urls)
        } else {
            padNames = Self.defaultPadNames
            engine?.useDefaultKit()
        }
    }

    func delete(_ kit: Kit) {
        try? FileManager.default.removeItem(at: kit.url)
        if selected == kit.id { apply(nil) }
        refresh()
    }

    // MARK: Importação

    private func uniqueURL(_ url: URL) -> URL {
        var candidate = url
        var i = 2
        let ext = url.pathExtension
        let base = url.deletingPathExtension().lastPathComponent
        while FileManager.default.fileExists(atPath: candidate.path) {
            let name = ext.isEmpty ? "\(base) \(i)" : "\(base) \(i).\(ext)"
            candidate = url.deletingLastPathComponent().appendingPathComponent(name)
            i += 1
        }
        return candidate
    }

    func importItems(_ urls: [URL]) {
        let fm = FileManager.default
        var imported: [String] = []
        var failed = 0

        for url in urls {
            let scoped = url.startAccessingSecurityScopedResource()
            defer { if scoped { url.stopAccessingSecurityScopedResource() } }

            let ext = url.pathExtension.lowercased()
            let isDir = (try? url.resourceValues(forKeys: [.isDirectoryKey]).isDirectory) ?? false

            do {
                if isDir {
                    let dest = uniqueURL(Self.root.appendingPathComponent(url.lastPathComponent))
                    try fm.copyItem(at: url, to: dest)
                    imported.append(dest.lastPathComponent)
                } else if ext == "zip" {
                    let dest = uniqueURL(Self.root.appendingPathComponent(url.deletingPathExtension().lastPathComponent))
                    try fm.createDirectory(at: dest, withIntermediateDirectories: true)
                    try fm.unzipItem(at: url, to: dest)
                    imported.append(dest.lastPathComponent)
                } else if Self.audioExtensions.contains(ext) {
                    let dir = Self.root.appendingPathComponent("Importados", isDirectory: true)
                    try fm.createDirectory(at: dir, withIntermediateDirectories: true)
                    try fm.copyItem(at: url, to: uniqueURL(dir.appendingPathComponent(url.lastPathComponent)))
                    if !imported.contains("Importados") { imported.append("Importados") }
                } else {
                    failed += 1
                }
            } catch {
                failed += 1
            }
        }

        refresh()
        if let first = imported.first, let kit = kits.first(where: { $0.id == first }) {
            apply(kit)
        }
        if imported.isEmpty {
            message = "Nada foi importado"
        } else if failed > 0 {
            message = "Importado, mas \(failed) item(ns) não funcionaram"
        } else {
            message = "Kit importado"
        }
    }
}
