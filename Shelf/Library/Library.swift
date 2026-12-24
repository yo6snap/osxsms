// SPDX-FileCopyrightText: 2026 Olivier Parra
// SPDX-FileContributor: Claude (Anthropic)
// SPDX-License-Identifier: MIT

import AppKit
import Observation
import UniformTypeIdentifiers

/// The catalog that the player opened, wherever it is, and its games as the disk gives them now. Its settings
/// apart, the app makes no file that the player did not ask for.
@MainActor @Observable
final class Library {
  private(set) var file: URL?       // the catalog that is open
  private(set) var isThere = false  // it is on the disk
  private(set) var recent: [URL]    // the last catalogs that the player opened, the newest first
  private(set) var covers: [Cover] = []
  private(set) var mistakes: [String] = []
  private var catalog: Catalog?     // what it said, the last time that it could be read
  private var stopped: (game: Game, message: Message)?  // the player wants to play it, and it cannot start
  private var end: NSKeyValueObservation?  // of the emulator that plays

  private let settings: UserDefaults
  private let start: Start
  private let comeBack: @MainActor () -> Void

  var games: [Game] { catalog?.games ?? [] }

  typealias Start = @MainActor (Emulator, URL) async throws -> NSRunningApplication

  /// The shelf opens the catalog that the argument `-Catalog <path>` names, or the last one of the player.
  init(settings: UserDefaults = .standard,
       start: @escaping Start = { try await $0.play($1) },
       comeBack: @escaping @MainActor () -> Void = { NSApp.activate() }) {
    self.settings = settings
    self.start = start
    self.comeBack = comeBack
    recent = (settings.stringArray(forKey: "RecentCatalogs") ?? []).map { URL(filePath: $0) }
    file = settings.string(forKey: "Catalog").map { .file($0, from: .currentDirectory()) } ?? recent.first
    read()
  }

  /// The shelf leaves the catalog that was open for this one, and opens it again the next time.
  func open(_ file: URL) {
    self.file = file
    remember([file] + recent.filter { $0.path != file.path })
    (catalog, covers, stopped) = (nil, [], nil)
    read()
  }

  private func remember(_ files: [URL]) {
    recent = Array(files.prefix(10))
    settings.set(recent.map(\.path), forKey: "RecentCatalogs")
  }

  /// The catalog that is open stays in the list, or the shelf would forget it.
  func clearRecent() {
    remember(file.map { [$0] } ?? [])
  }

  /// When the app starts, and each time it comes to the front: the player may have changed the catalog or a
  /// picture. A catalog that cannot be read leaves the shelf as it was.
  func read() {
    guard let file else { return }
    isThere = FileManager.default.fileExists(atPath: file.path)
    do {
      let catalog = try Catalog(Data(contentsOf: file), at: file)
      let height = Cover.height(for: catalog.games.count)
      covers = catalog.games.map { Cover(of: $0, picture: catalog.cover(of: $0), height: height) }
      mistakes = catalog.mistakes + missingFolders(of: catalog) + zip(catalog.games, covers).compactMap {
        mistake($0, catalog.cover(of: $0), $1)
      }
      if catalog.games.isEmpty && mistakes.isEmpty {
        mistakes = ["There is no game in \(file.lastPathComponent) yet."]
      }
      self.catalog = catalog
      // The game may have come, or its box may have left.
      stopped = stopped.flatMap { stopped in
        games.contains(stopped.game) ? obstacle(to: stopped.game).map { (stopped.game, $0) } : nil
      }
    } catch {
      mistakes = [isThere ? error.localizedDescription : Self.missing(file)]
      stopped = nil  // the player was in the catalog: this comes first
    }
  }

  private static func missing(_ file: URL) -> String {
    "There is no “\(file.lastPathComponent)” in “\(file.deletingLastPathComponent().short)”."
  }

  /// A folder that the catalog names, and that is not there.
  private func missingFolders(of catalog: Catalog) -> [String] {
    [("files", catalog.files), ("covers", catalog.covers)].filter { !$1.isFolder }.map {
      "\"\($0)\" names “\($1.short)”, which is not a folder."
    }
  }

  /// A cover that is not there, or that is not a picture. The app drew another one.
  private func mistake(_ game: Game, _ picture: URL?, _ cover: Cover) -> String? {
    guard let picture, cover.picture == nil else { return nil }
    let what = FileManager.default.fileExists(atPath: picture.path) ? "a picture" : "there"
    return "The cover of “\(game.title)” is not \(what): “\(picture.short)”."
  }

  /// The one that the player chose.
  private var emulator: Emulator { Emulator(path: settings.string(forKey: "Emulator")) }

  /// The second click on a box. The region of the game gives the console, unless the player chose one. The
  /// shelf comes back to the front when the emulator ends, whether it quits or crashes.
  func play(_ game: Game, on console: Region? = nil) {
    stopped = obstacle(to: game, on: console).map { (game, $0) }
    guard stopped == nil, let file = catalog.flatMap({ GameFile.find($0.file(of: game)) }) else { return }
    let emulator = emulator
    Task {
      do {
        let running = try await start(emulator, file)
        end = running.observe(\.isTerminated, options: .initial) { [comeBack] _, _ in
          if running.isTerminated {             // the observer keeps it: macOS crashes if it goes first
            MainActor.assumeIsolated(comeBack)  // macOS says it on the main thread
          }
        }
      } catch {
        let text = "\(emulator.name) did not start. \(error.localizedDescription)"
        stopped = (game, Message(text: text, actions: []))
      }
    }
  }

  /// What stops a game, and what the player can do about it.
  private func obstacle(to game: Game, on console: Region? = nil) -> Message? {
    guard let file = catalog?.file(of: game) else { return nil }
    if GameFile.find(file) == nil {
      let folder = file.deletingLastPathComponent()
      let page = game.page.map { [Message.Action.openPage($0)] } ?? []
      let place = folder.isFolder ? Message.Action.openFolder(folder) : .editCatalog
      return Message(text: Self.missing(file), actions: page + [place])
    }
    if emulator == .osxsms && (console ?? game.region) == .eu {
      let text = "“\(game.title)” is a European game, and there is no European console here yet."
      return Message(text: text, actions: [.playOnTheAmericanConsole])
    }
    return nil
  }

  /// The box goes back to the row.
  func putBack() {
    stopped = nil
  }

  /// The line at the bottom of the shelf: what is wrong first, and what the player can do about it.
  var message: Message? {
    if let stopped { return stopped.message }
    guard file != nil else {
      return Message(text: "No catalog is open.", actions: [.openCatalog, .newCatalog])
    }
    guard let first = mistakes.first else { return nil }
    let others = mistakes.count > 1 ? " And \(mistakes.count - 1) more." : ""
    return Message(text: first + others, actions: isThere ? [.editCatalog] : [.openCatalog, .newCatalog])
  }

  func perform(_ action: Message.Action) {
    switch action {
    case .newCatalog: newCatalog()
    case .openCatalog: openCatalog()
    case .editCatalog: editCatalog()
    case .openFolder(let folder): NSWorkspace.shared.open(folder)
    case .openPage(let page): NSWorkspace.shared.open(page)
    case .playOnTheAmericanConsole:
      if let game = stopped?.game { play(game, on: .us) }
    }
  }

  // MARK: The File menu

  func newCatalog() {
    let panel = NSSavePanel()
    panel.allowedContentTypes = [.json]
    panel.nameFieldStringValue = "catalog.json"
    guard panel.runModal() == .OK, let file = panel.url else { return }
    do {
      try makeCatalog(at: file)
    } catch {
      NSApp.presentError(error)
    }
  }

  /// If a file is there already, the panel has asked the player whether to replace it.
  func makeCatalog(at file: URL) throws {
    try Data(NewCatalog.text.utf8).write(to: file, options: .atomic)
    open(file)
  }

  func openCatalog() {
    let panel = NSOpenPanel()
    panel.allowedContentTypes = [.json] + [UTType(filenameExtension: "json5")].compactMap { $0 }
    if panel.runModal() == .OK, let file = panel.url {
      open(file)
    }
  }

  /// In the app of the player for this kind of file, or in the Finder when there is none.
  func editCatalog() {
    if let file, !NSWorkspace.shared.open(file) {
      showCatalog()
    }
  }

  func showCatalog() {
    NSWorkspace.shared.activateFileViewerSelecting([file].compactMap { $0 })
  }
}

struct Message: Equatable {
  var text: String
  var actions: [Action]

  enum Action: Hashable {
    case newCatalog
    case openCatalog
    case editCatalog
    case openFolder(URL)
    case openPage(URL)
    case playOnTheAmericanConsole

    var title: String {
      switch self {
      case .newCatalog: "New Catalog…"
      case .openCatalog: "Open Catalog…"
      case .editCatalog: "Edit Catalog"
      case .openFolder: "Open the Folder"
      case .openPage: "Open the Page"
      case .playOnTheAmericanConsole: "Play on the American Console"
      }
    }
  }
}
