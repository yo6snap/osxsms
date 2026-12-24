// SPDX-FileCopyrightText: 2026 Olivier Parra
// SPDX-FileContributor: Claude (Anthropic)
// SPDX-License-Identifier: MIT

import AppKit

/// What plays the games: the osxsms inside the shelf, another app, or a core of RetroArch (ADR 0014).
enum Emulator: Hashable {
  case osxsms
  case app(URL)
  case core(URL)

  /// The setting `Emulator` is the path of an app or of a core, and nothing for osxsms.
  init(path: String?) {
    guard let path, !path.isEmpty else {
      self = .osxsms
      return
    }
    let file = URL(filePath: path)
    self = file.pathExtension == "dylib" ? .core(file) : .app(file)
  }

  var path: String {
    switch self {
    case .osxsms: ""
    case .app(let file), .core(let file): file.path
    }
  }

  var name: String {
    switch self {
    case .osxsms: "osxsms"
    case .app(let app): app.deletingPathExtension().lastPathComponent
    case .core(let core): Self.info(of: core)["corename"] ?? core.lastPathComponent
    }
  }

  /// macOS starts the emulator with the game, or gives it to the one that already runs.
  ///
  /// This is all that an app needs. RetroArch also wants a core, and only takes it with the game on its
  /// command line, which macOS keeps from an app that already runs.
  @MainActor @discardableResult
  func play(_ game: URL, retroArch: URL? = Emulator.retroArch) async throws -> NSRunningApplication {
    let configuration = NSWorkspace.OpenConfiguration()
    var app = Bundle.main.bundleURL.appending(path: "Contents/Helpers/osxsms.app")
    switch self {
    case .osxsms: break
    case .app(let other): app = other
    case .core(let core):
      guard let retroArch else { throw NoRetroArch() }
      app = retroArch
      configuration.arguments = ["-L", core.path, game.path]
    }
    return try await NSWorkspace.shared.open([game], withApplicationAt: app, configuration: configuration)
  }

  // MARK: RetroArch

  struct NoRetroArch: LocalizedError {
    var errorDescription: String? { "RetroArch is not on this Mac." }
  }

  /// Its two projects for the Mac do not have the same identifier.
  static var retroArch: URL? {
    ["com.libretro.dist.RetroArch", "com.libretro.RetroArch"].lazy
      .compactMap { NSWorkspace.shared.urlForApplication(withBundleIdentifier: $0) }.first
  }

  /// The cores that play a Master System game, among those that RetroArch has downloaded.
  static func cores(in folder: URL = .applicationSupportDirectory.appending(path: "RetroArch")) -> [Self] {
    let files = try? FileManager.default.contentsOfDirectory(at: folder.appending(path: "cores"),
                                                             includingPropertiesForKeys: nil)
    return (files ?? [])
      .filter { info(of: $0)["supported_extensions"]?.split(separator: "|").contains("sms") ?? false }
      .map { .core($0) }
      .sorted { $0.name < $1.name }
  }

  /// What RetroArch says of a core, in the file of the same name in the folder next to it: `key = "value"`.
  private static func info(of core: URL) -> [String: String] {
    let name = core.deletingPathExtension().appendingPathExtension("info").lastPathComponent
    let file = core.deletingLastPathComponent().deletingLastPathComponent().appending(path: "info/\(name)")
    let text = (try? String(contentsOf: file, encoding: .utf8)) ?? ""
    return text.split(whereSeparator: \.isNewline).reduce(into: [:]) { info, line in
      let sides = line.split(separator: "=", maxSplits: 1)
      if sides.count == 2 {
        info[sides[0].trimmingCharacters(in: .whitespaces)] =
          sides[1].trimmingCharacters(in: CharacterSet(charactersIn: "\" "))
      }
    }
  }
}
