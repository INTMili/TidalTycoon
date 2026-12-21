import Foundation
import TycoonCore

/// Reads and writes the game as JSON in Application Support.
struct SaveFile {
    let url: URL

    init(fileName: String = "tidal-tycoon-save.json") {
        let folder = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        url = folder.appendingPathComponent(fileName)
    }

    func load() -> GameState? {
        guard let data = try? Data(contentsOf: url) else { return nil }
        return try? JSONDecoder().decode(GameState.self, from: data)
    }

    func save(_ state: GameState) {
        guard let data = try? JSONEncoder().encode(state) else { return }
        try? data.write(to: url, options: .atomic)
    }

    func erase() {
        try? FileManager.default.removeItem(at: url)
    }
}
