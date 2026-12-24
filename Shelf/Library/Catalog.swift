// SPDX-FileCopyrightText: 2026 Olivier Parra
// SPDX-FileContributor: Claude (Anthropic)
// SPDX-License-Identifier: MIT

import Foundation

/// A game of the shelf, as the catalog describes it.
struct Game: Equatable {
  var file: String    // its path, where a `*` in the name stands for any characters
  var title: String
  var author: String?
  var year: Int?
  var region = Region.us
  var box = Box.fat
  var cover: String?  // the path of a picture; without it, the app draws the cover
  var page: URL?      // where its author gives the game away
}

/// It qualifies the complete product, that is, the game: its box, the cartridge or the card, the manual… It
/// states the geographical area targeted for the sale of this product, and can serve as a hint to select the
/// console to use.
enum Region: String {
  case us = "US"
  case eu = "EU"
}

/// What a catalog says: the games, in the order of the shelf. A player writes it by hand, so each mistake
/// comes back as a sentence that says where it is.
struct Catalog: Equatable {
  let files: URL   // the folder where the path of a game starts
  let covers: URL  // and the one where the path of a cover starts
  private(set) var games: [Game] = []
  private(set) var mistakes: [String] = []

  /// The mistake that stops the reader. Nothing can be said of the games.
  struct Unreadable: LocalizedError, Equatable {
    var mistake: String
    var errorDescription: String? { mistake }
  }

  /// A path starts from the folder of the catalog, unless the catalog names another one.
  init(_ data: Data, at url: URL) throws {
    let name = url.lastPathComponent
    // The text comes without the mark that some editors put before it, or it would shift the places below.
    guard let text = String(data: data, encoding: .utf8) else {
      throw Unreadable(mistake: "The text of \(name) must be saved in UTF-8.")
    }
    let decoder = JSONDecoder()
    decoder.allowsJSON5 = true
    let contents: Contents
    do {
      contents = try decoder.decode(Contents.self, from: Data(text.utf8))
    } catch DecodingError.dataCorrupted(let context) {
      throw Unreadable(mistake: Self.mistake(context.underlyingError as NSError?, in: text, of: name))
    } catch {
      throw Unreadable(mistake: "The list of games is missing in \(name): { games: [ … ] }.")
    }
    let folder = url.deletingLastPathComponent()
    files = .file(contents.files ?? "", from: folder)
    covers = .file(contents.covers ?? "", from: folder)
    mistakes = contents.mistakes.map { "\(name): \($0)." }
    for (i, block) in contents.games.enumerated() {
      let title = (block.game?.title ?? block.title).map { ", “\($0)”" } ?? ""
      mistakes += block.mistakes.map { "Game \(i + 1) of \(name)\(title): \($0)." }
      games += block.game.map { [$0] } ?? []
    }
  }

  func file(of game: Game) -> URL {
    .file(game.file, from: files)
  }

  func cover(of game: Game) -> URL? {
    game.cover.map { .file($0, from: covers) }
  }

  /// Where the reader stopped, and what is often wrong there.
  private static func mistake(_ error: NSError?, in text: String, of name: String) -> String {
    // macOS gives the index of the byte, but its documentation does not say so.
    guard let index = error?.userInfo["NSJSONSerializationErrorIndex"] as? Int,
          let found = String(decoding: text.utf8.dropFirst(index), as: UTF8.self).first else {
      return "\(name) ends too early: a quote, a bracket, a brace or a comment is not closed."
    }
    let before = String(decoding: text.utf8.prefix(index), as: UTF8.self)
    let lines = before.split(omittingEmptySubsequences: false) { $0.isNewline }
    let place = "Line \(lines.count), column \(lines.last!.count + 1) of \(name)"
    if "“”„«»‘’".contains(found) {
      return "\(place): the quotes must be straight, \"like this\"."
    }
    let last = before.last { !$0.isWhitespace }
    if let last, last.isLetter || last.isNumber || "\"'}]".contains(last),
       found.isLetter || found.isNumber || "\"'{[".contains(found) {
      return "\(place): a comma or a quote is missing before “\(found)”."
    }
    return "\(place): “\(found)” is not expected here."
  }
}

private let someText = "a text between quotes"

/// The whole file.
private struct Contents: Decodable {
  let files: String?
  let covers: String?
  let games: [Block]
  private(set) var mistakes: [String] = []

  private enum Key: String, CodingKey {
    case files, covers, games
  }

  init(from decoder: Decoder) throws {
    let keys = try decoder.container(keyedBy: Key.self)
    games = try keys.decode([Block].self, forKey: .games)
    files = keys.read(.files, someText, &mistakes)
    covers = keys.read(.covers, someText, &mistakes)
  }
}

/// One game of the file.
private struct Block: Decodable {
  private(set) var title: String?
  private(set) var game: Game?
  private(set) var mistakes: [String] = []

  private enum Key: String, CodingKey {
    case file, title, author, year, region, box, cover, page
  }

  init(from decoder: Decoder) throws {
    guard let keys = try? decoder.container(keyedBy: Key.self) else {
      mistakes = ["it must look like this: { file: \"Example.zip\" }"]
      return
    }
    title = keys.read(.title, someText, &mistakes)
    guard let file: String = keys.read(.file, someText, &mistakes) else {
      if (try? keys.decodeNil(forKey: .file)) ?? true {
        mistakes.append("\"file\" is missing")
      }
      return
    }
    // The Finder hides the end of the names, so it is easy to forget.
    guard file.hasSuffix("*") || GameFile.isGame(file) else {
      mistakes.append("\"file\" must end with .sms or .zip")
      return
    }
    var game = Game(file: file, title: title ?? URL(filePath: file).deletingPathExtension().lastPathComponent)
    game.author = keys.read(.author, someText, &mistakes)
    game.year = keys.read(.year, "a number", &mistakes)
    let regions = "\"US\" or \"EU\""
    if let region: String = keys.read(.region, regions, &mistakes) {
      if let region = Region(rawValue: region.uppercased()) {
        game.region = region
      } else {
        mistakes.append("\"region\" must be \(regions)")
      }
    }
    game.box = keys.read(.box, "\"fat\" or \"slim\"", &mistakes) ?? .fat
    game.cover = keys.read(.cover, someText, &mistakes)
    if let page: String = keys.read(.page, someText, &mistakes) {
      if let url = URL(string: page), ["http", "https"].contains(url.scheme?.lowercased()) {
        game.page = url
      } else {
        mistakes.append("\"page\" must be a web address, like https://…")
      }
    }
    self.game = game
  }
}

private extension KeyedDecodingContainer {
  /// Each key is read on its own, so a mistake in one of them hides neither the others nor the box.
  func read<Value: Decodable>(_ key: Key, _ expected: String, _ mistakes: inout [String]) -> Value? {
    do {
      return try decodeIfPresent(Value.self, forKey: key)
    } catch {
      mistakes.append("\"\(key.stringValue)\" must be \(expected)")
      return nil
    }
  }
}
