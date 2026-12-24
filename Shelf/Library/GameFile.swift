// SPDX-FileCopyrightText: 2026 Olivier Parra
// SPDX-FileContributor: Claude (Anthropic)
// SPDX-License-Identifier: MIT

import Foundation

/// The file of a game, as the catalog names it: a path, where a `*` in the name stands for any characters.
enum GameFile {
  static func isGame(_ name: String) -> Bool {
    ["sms", "zip"].contains((name as NSString).pathExtension.lowercased())
  }

  /// The game at this path, or nothing when it is not there.
  static func find(_ path: URL) -> URL? {
    let name = path.lastPathComponent
    guard name.contains("*") else {
      // Only a star needs the list of the folder. In Documents, macOS asks the player before it gives one.
      return FileManager.default.fileExists(atPath: path.path) ? path : nil
    }
    let folder = path.deletingLastPathComponent()
    let names = (try? FileManager.default.contentsOfDirectory(atPath: folder.path)) ?? []
    return last(name, among: names).map { folder.appending(path: $0) }
  }

  /// The last name that `name` can stand for, in the order of the Finder: version 1.10 comes after 1.9.
  static func last(_ name: String, among names: [String]) -> String? {
    // The same accent can be written in two ways, and the Finder does not always use the one of the keyboard.
    let pattern = NSRegularExpression.escapedPattern(for: name.precomposedStringWithCanonicalMapping)
      .replacingOccurrences(of: "\\*", with: ".*")
    return names
      .filter { isGame($0) && !$0.hasPrefix(".") }
      .filter {
        $0.precomposedStringWithCanonicalMapping
          .range(of: "^\(pattern)$", options: [.regularExpression, .caseInsensitive]) != nil
      }
      .max { $0.localizedStandardCompare($1) == .orderedAscending }
  }
}

extension URL {
  /// A path as a player writes it: from the root of the disk, from the home folder with a `~`, or from
  /// `folder`.
  static func file(_ path: String, from folder: URL) -> URL {
    // URL expands a tilde by itself on macOS 27; NSString does it on every system.
    let path = (path as NSString).expandingTildeInPath
    return (path.hasPrefix("/") ? URL(filePath: path) : folder.appending(path: path)).standardizedFileURL
  }

  /// The path, for a message: the home folder is a `~`.
  var short: String { (path as NSString).abbreviatingWithTildeInPath }

  var isFolder: Bool {
    var isFolder: ObjCBool = false
    return FileManager.default.fileExists(atPath: path, isDirectory: &isFolder) && isFolder.boolValue
  }
}
