// SPDX-FileCopyrightText: 2026 Olivier Parra
// SPDX-FileContributor: Claude (Anthropic)
// SPDX-License-Identifier: MIT

import Foundation
import Testing

@MainActor
final class LibraryTests {
  private let folder = URL.temporaryDirectory.appending(path: UUID().uuidString)
  private let settings: UserDefaults
  private var started: [String] = []  // the games that the shelf gave to the emulator

  private var catalog: URL { folder.appending(path: "Mine.json") }
  private var place: URL { catalog.deletingLastPathComponent() }  // the folder, as the shelf writes it

  /// The settings are a file of the folder, not one of the player.
  init() throws {
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    settings = try #require(UserDefaults(suiteName: folder.appending(path: "Settings").path))
  }

  deinit {
    try? FileManager.default.removeItem(at: folder)
  }

  private func write(_ text: String, to file: URL? = nil) throws {
    try Data(text.utf8).write(to: file ?? catalog)
  }

  private func library() -> Library {
    Library(settings: settings, start: { [weak self] in
      self?.started.append("\($0.name) \($1.path)")
      return .current
    }, comeBack: {})
  }

  private func library(_ text: String) throws -> Library {
    try write(text)
    let library = library()
    library.open(catalog)
    return library
  }

  /// A game starts in a task of its own, after the click.
  private func until(_ condition: () -> Bool) async {
    while !condition() {
      await Task.yield()
    }
  }

  // MARK: Which catalog

  @Test("The first time, the shelf is empty, says so, and makes nothing on the disk")
  func firstTime() throws {
    let library = library()
    library.read()
    #expect(library.file == nil && library.games == [] && !library.isThere && library.recent == [])
    #expect(library.message == Message(text: "No catalog is open.", actions: [.openCatalog, .newCatalog]))
    #expect(try FileManager.default.contentsOfDirectory(atPath: folder.path) == [])
  }

  @Test("A new catalog goes where the player says, and opens")
  func newCatalog() throws {
    let library = library()
    try library.makeCatalog(at: catalog)
    #expect(try String(contentsOf: catalog, encoding: .utf8) == NewCatalog.text)
    #expect(library.file == catalog && library.isThere && library.message == nil)
    #expect(library.games.map(\.title) == [
      "Stygian Quest", "Lunar Skirmish", "Yōkai Ninja", "Heroes Against Demons", "Bara Burū", "Copper",
      "Copper Xmas",
    ])
  }

  @Test("The shelf opens the last catalog again")
  func lastOne() throws {
    let other = folder.appending(path: "Other.json")
    try write(#"{ games: [ { file: "B.zip" } ] }"#, to: other)
    try library(#"{ games: [ { file: "A.zip" } ] }"#).open(other)
    let library = library()
    #expect(library.file == other && library.games.map(\.title) == ["B"])
    #expect(library.recent == [other, catalog])
  }

  @Test("The argument comes first, and the shelf does not remember it")
  func argument() throws {
    let other = folder.appending(path: "Other.json")
    try write(#"{ games: [ { file: "B.zip" } ] }"#, to: other)
    _ = try library(#"{ games: [ { file: "A.zip" } ] }"#)
    settings.set(other.path, forKey: "Catalog")
    let library = library()
    #expect(library.file == other && library.games.map(\.title) == ["B"] && library.recent == [catalog])
  }

  @Test("The last ten catalogs are in the menu, the newest first, and each of them once")
  func recent() throws {
    let library = library()
    let files = (0..<12).map { folder.appending(path: "\($0).json") }
    for file in files + [files[5]] {
      library.open(file)
    }
    #expect(library.recent.map(\.lastPathComponent) == [
      "5.json", "11.json", "10.json", "9.json", "8.json", "7.json", "6.json", "4.json", "3.json", "2.json",
    ])
    library.clearRecent()
    #expect(library.recent == [files[5]] && self.library().file == files[5])
  }

  @Test("A catalog that is not there says where it should be, and nothing is made in its place")
  func missingCatalog() throws {
    settings.set(folder.path + "/No Such Folder/Mine.json", forKey: "Catalog")
    let library = library()
    let text = "There is no “Mine.json” in “\(folder.path)/No Such Folder”."
    #expect(library.message == Message(text: text, actions: [.openCatalog, .newCatalog]))
    #expect(library.games == [] && !library.isThere)
    #expect(!FileManager.default.fileExists(atPath: folder.path + "/No Such Folder"))
  }

  @Test("A catalog that leaves keeps its shelf, and one that comes shows it")
  func comesAndGoes() throws {
    let library = try library(#"{ games: [ { file: "A.zip" } ] }"#)
    try FileManager.default.removeItem(at: catalog)
    library.read()
    #expect(library.games.map(\.title) == ["A"] && !library.isThere)
    #expect(library.message?.text == "There is no “Mine.json” in “\(folder.path)”.")
    try write(#"{ games: [ { file: "B.zip" } ] }"#)
    library.read()
    #expect(library.games.map(\.title) == ["B"] && library.isThere && library.message == nil)
  }

  @Test("Another catalog takes the place of the first one, even when it cannot be read")
  func anotherOne() throws {
    let library = try library(#"{ games: [ { file: "A.zip" } ] }"#)
    library.play(library.games[0])
    let other = folder.appending(path: "Other.json")
    try write("{ games: [", to: other)
    library.open(other)
    #expect(library.games == [] && library.covers == [])
    #expect(library.message?.text.hasPrefix("Other.json ends too early") == true)
    #expect(library.message?.actions == [.editCatalog])
    library.open(catalog)
    #expect(library.games.map(\.title) == ["A"] && library.message == nil)
  }

  // MARK: What it says

  @Test("The shelf shows the games of the catalog, in its order, and no other file")
  func order() throws {
    try Data().write(to: folder.appending(path: "Other.zip"))
    let library = try library(#"{ games: [ { file: "B.zip" }, { file: "A.zip", title: "First" } ] }"#)
    #expect(library.games.map(\.title) == ["B", "First"])
    #expect(library.covers.map(\.title) == ["B", "First"])
    #expect(library.mistakes == [])
  }

  @Test("A catalog that cannot be read leaves the shelf as it was, until it is repaired")
  func broken() throws {
    let library = try library(#"{ games: [ { file: "A.zip" } ] }"#)
    try write(#"{ games: [ { file: "A.zip" }, { file: "B.zip ] }"#)
    library.read()
    #expect(library.games.map(\.title) == ["A"] && library.covers.map(\.title) == ["A"])
    #expect(library.mistakes.count == 1)
    try write(#"{ games: [ { file: "A.zip" }, { file: "B.zip" } ] }"#)
    library.read()
    #expect(library.games.map(\.title) == ["A", "B"])
    #expect(library.mistakes == [])
  }

  @Test("A catalog that cannot be opened gives the reason of the system")
  func closed() throws {
    try write("{ games: [] }")
    try FileManager.default.setAttributes([.posixPermissions: 0], ofItemAtPath: catalog.path)
    let library = library()
    library.open(catalog)
    #expect(library.games == [] && library.isThere)
    #expect(library.mistakes.count == 1 && library.mistakes[0].contains("Mine.json"))
  }

  @Test("The first mistake is on the line at the bottom, with the way to the catalog")
  func message() throws {
    let library = try library(#"{ games: [ { file: "A.zip" } ] }"#)
    #expect(library.message == nil)
    try write(#"{ games: [ { file: "A.zip", box: "big" } ] }"#)
    library.read()
    let mistake = #"Game 1 of Mine.json, “A”: "box" must be "fat" or "slim"."#
    #expect(library.message == Message(text: mistake, actions: [.editCatalog]))
    try write(#"{ games: [ { file: "A.zip", box: "big", cover: "A.png" } ] }"#)
    library.read()
    #expect(library.message?.text == mistake + " And 1 more.")
    try write(#"{ games: [ { title: "A" } ] }"#)
    library.read()
    #expect(library.message?.text == #"Game 1 of Mine.json, “A”: "file" is missing."#)
    try write("{ games: [] }")
    library.read()
    #expect(library.message?.text == "There is no game in Mine.json yet.")
  }

  @Test("A cover that is not there, or that is not a picture, says so")
  func covers() throws {
    let scans = folder.appending(path: "Scans")
    try FileManager.default.createDirectory(at: scans, withIntermediateDirectories: false)
    try Data("text".utf8).write(to: scans.appending(path: "B.png"))
    let library = try library("""
      { covers: "Scans", games: [ { file: "A.zip", cover: "A.png" }, { file: "B.zip", cover: "B.png" } ] }
      """)
    #expect(library.mistakes == [
      "The cover of “A” is not there: “\(scans.path)/A.png”.",
      "The cover of “B” is not a picture: “\(scans.path)/B.png”.",
    ])
  }

  @Test("A folder that the catalog names, and that is not there, says so at once")
  func folders() throws {
    try Data().write(to: folder.appending(path: "Text"))
    let library = try library(#"{ files: "Roms", covers: "Text", games: [ { file: "A.zip" } ] }"#)
    #expect(library.mistakes == [
      #""files" names “\#(folder.path)/Roms”, which is not a folder."#,
      #""covers" names “\#(folder.path)/Text”, which is not a folder."#,
    ])
    #expect(library.games.count == 1)
  }

  @Test("Two readings of the same catalog give the same shelf")
  func nothingChanged() throws {
    let library = try library(#"{ games: [ { file: "A.zip" }, { file: "B.zip", cover: "B.png" } ] }"#)
    let (games, covers) = (library.games, library.covers)
    library.read()
    #expect(library.games == games && library.covers == covers)
  }

  // MARK: The second click

  @Test("The second click starts the last version of the game")
  func play() async throws {
    let roms = folder.appending(path: "Roms")
    try FileManager.default.createDirectory(at: roms, withIntermediateDirectories: false)
    for version in ["1.9", "1.10"] {
      try Data().write(to: roms.appending(path: "A-\(version).zip"))
    }
    let library = try library(#"{ files: "Roms", games: [ { file: "A-*.zip" } ] }"#)
    library.play(library.games[0])
    #expect(library.message == nil)
    await until { !started.isEmpty }
    #expect(started == ["osxsms \(roms.path)/A-1.10.zip"])
  }

  @Test("A European game waits for its console, unless the player takes the American one")
  func european() async throws {
    let library = try library(#"{ games: [ { file: "A.zip", region: "EU" } ] }"#)
    library.play(library.games[0])
    #expect(library.message?.text == "There is no “A.zip” in “\(folder.path)”.")
    try Data().write(to: folder.appending(path: "A.zip"))
    library.read()
    let text = "“A” is a European game, and there is no European console here yet."
    #expect(library.message == Message(text: text, actions: [.playOnTheAmericanConsole]))
    library.play(library.games[0])
    #expect(library.message?.text == text)
    library.perform(.playOnTheAmericanConsole)
    #expect(library.message == nil)
    await until { !started.isEmpty }
    #expect(started == ["osxsms \(folder.path)/A.zip"])
  }

  @Test("Another emulator has its own consoles: it gets the European games too")
  func anotherEmulator() async throws {
    try Data().write(to: folder.appending(path: "A.zip"))
    let library = try library(#"{ games: [ { file: "A.zip", region: "EU" } ] }"#)
    settings.set("/Applications/Another.app", forKey: "Emulator")
    library.play(library.games[0])
    #expect(library.message == nil)
    await until { !started.isEmpty }
    #expect(started == ["Another \(folder.path)/A.zip"])
  }

  @Test("The second click on a game that is not there says where it should be, and where to find it")
  func missingGame() throws {
    let page = "https://example.org/a"
    let library = try library(#"""
      { games: [ { file: "A-*.zip", page: "\#(page)" }, { file: "B.zip", box: "big" }, { file: "C/C.zip" } ] }
      """#)
    let mistake = library.message
    library.play(library.games[0])
    let missing = Message(text: "There is no “A-*.zip” in “\(folder.path)”.",
                          actions: [.openPage(URL(string: page)!), .openFolder(place)])
    #expect(library.message == missing)

    // The player comes back from the page without the game, then with it.
    library.read()
    #expect(library.message == missing)
    try Data().write(to: folder.appending(path: "A-1.0.zip"))
    library.read()
    #expect(library.message == mistake)

    library.play(library.games[1])
    #expect(library.message?.actions == [.openFolder(place)])
    library.putBack()
    #expect(library.message == mistake)

    // The folder is not there either: only the catalog can say another one.
    library.play(library.games[2])
    #expect(library.message == Message(text: "There is no “C.zip” in “\(folder.path)/C”.",
                                       actions: [.editCatalog]))

    // The game leaves the catalog while its box is out.
    try write(#"{ games: [ { file: "A-1.0.zip" } ] }"#)
    library.read()
    #expect(library.message == nil)
  }

  @Test("A catalog that breaks after the second click says so at once")
  func brokenAfterTheClick() throws {
    let library = try library(#"{ games: [ { file: "A.zip" } ] }"#)
    library.play(library.games[0])
    #expect(library.message?.actions == [.openFolder(place)])
    try write(#"{ games: [ { file: "B.zip" ] }"#)
    library.read()
    #expect(library.message?.actions == [.editCatalog])
  }

  @Test("An emulator that does not start says why")
  func noEmulator() async throws {
    try write(#"{ games: [ { file: "A.zip" } ] }"#)
    try Data().write(to: folder.appending(path: "A.zip"))
    let library = Library(settings: settings) { _, _ in throw CocoaError(.fileNoSuchFile) }
    library.open(catalog)
    library.play(library.games[0])
    await until { library.message != nil }
    #expect(library.message?.text.hasPrefix("osxsms did not start. ") == true)
    library.putBack()
    #expect(library.message == nil)
    settings.set("/Applications/Another.app", forKey: "Emulator")
    library.play(library.games[0])
    await until { library.message != nil }
    #expect(library.message?.text.hasPrefix("Another did not start. ") == true)
  }
}
