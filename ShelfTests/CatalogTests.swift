// SPDX-FileCopyrightText: 2026 Olivier Parra
// SPDX-FileContributor: Claude (Anthropic)
// SPDX-License-Identifier: MIT

import Foundation
import Testing

struct CatalogTests {
  private func catalog(_ text: String) throws -> Catalog {
    try Catalog(Data(text.utf8), at: URL(filePath: "/Games/Mine.json"))
  }

  @Test("A new catalog has no mistake, and the pages of its games are safe. Our demos have their own")
  func new() throws {
    let new = try catalog(NewCatalog.text)
    #expect(new.games.count == 7 && new.mistakes == [])
    #expect(new.games.dropLast(2).allSatisfy {
      $0.page?.absoluteString.hasPrefix("https://www.smspower.org/") == true
    })
    #expect(new.games.suffix(2).map(\.title) == ["Copper", "Copper Xmas"])
    #expect(new.games.suffix(2).map(\.page?.absoluteString) == [
      "https://github.com/yo6snap/osxsms/releases/tag/copper-v1.0",
      "https://github.com/yo6snap/osxsms/releases/tag/copper-xmas-v1.0",
    ])
    #expect(new.games.filter { $0.box == .slim }.map(\.title) == ["Bara Burū", "Copper Xmas"])
  }

  @Test("A new catalog finds its games under the names that their authors give them", arguments: [
    "StygianQuest-SMS-1.9.zip", "LunarSkirmish-SMS-v64.zip", "YokaiNinja-SMS-1.04c.zip",
    "HeroesAgainstDemons-SMS-1.04b.zip", "BaraBurū-SMS-1.00.zip", "BaraBuru-SMS-1.00.zip", "copper.sms",
    "copper-xmas.sms",
  ])
  func newFiles(name: String) throws {
    let files = try catalog(NewCatalog.text).games.map(\.file)
    #expect(files.filter { GameFile.last($0, among: [name]) != nil }.count == 1)
  }

  @Test("Only the file is required")
  func defaults() throws {
    let catalog = try catalog(#"{ games: [ { file: "Example.zip" } ] }"#)
    #expect(catalog.games == [Game(file: "Example.zip", title: "Example")])
    #expect(catalog.games[0].box == .fat && catalog.games[0].region == .us)
    #expect(catalog.mistakes == [])
  }

  @Test("The paths start from the folder of the catalog, or from the folders that it names", arguments: [
    ("", "/Games", "/Games"),
    (#"files: "roms", covers: "../Scans","#, "/Games/roms", "/Scans"),
    (#"covers: "/Pictures/Boxes","#, "/Games", "/Pictures/Boxes"),
  ])
  func folders(keys: String, files: String, covers: String) throws {
    let catalog = try catalog("{ \(keys) games: [ { file: \"USA/A.zip\", cover: \"A.png\" } ] }")
    #expect(catalog.mistakes == [] && catalog.games[0].title == "A")
    #expect(catalog.file(of: catalog.games[0]).path == files + "/USA/A.zip")
    #expect(catalog.cover(of: catalog.games[0])?.path == covers + "/A.png")
  }

  @Test("A mistake in a folder keeps the games")
  func wrongFolder() throws {
    let catalog = try catalog(#"{ files: 3, covers: ["a"], games: [ { file: "A.zip" } ] }"#)
    #expect(catalog.games.count == 1 && catalog.files.path == "/Games" && catalog.covers.path == "/Games")
    #expect(catalog.mistakes == [
      #"Mine.json: "files" must be a text between quotes."#,
      #"Mine.json: "covers" must be a text between quotes."#,
    ])
  }

  @Test("The region is the one of the sale, in capitals or not", arguments: [
    ("US", Region.us), ("EU", .eu), ("eu", .eu), ("Us", .us),
  ])
  func region(text: String, region: Region) throws {
    let catalog = try catalog("{ games: [ { file: \"A.zip\", region: \"\(text)\" } ] }")
    #expect(catalog.games[0].region == region && catalog.mistakes == [])
  }

  @Test("Every key, with comments, trailing commas, and keys that nobody knows")
  func everyKey() throws {
    let catalog = try catalog("""
      {
        // My shelf
        name: "Mine",
        games: [
          {
            file: 'Second-*.sms', title: "The \\"Second\\"", author: "A. Developer", year: 2024,
            box: "slim", cover: "Second.png", page: "https://example.org/Bū",
            silver_grid: true, /* not yet */
          },
          { "file": "First.zip" },
        ],
      }
      """)
    #expect(catalog.mistakes == [])
    #expect(catalog.games.map(\.title) == ["The \"Second\"", "First"])
    let game = catalog.games[0]
    #expect(game == Game(file: "Second-*.sms", title: "The \"Second\"", author: "A. Developer", year: 2024,
                         box: .slim, cover: "Second.png", page: URL(string: "https://example.org/B%C5%AB")))
  }

  @Test("A star can stand for the end of the name")
  func starAtTheEnd() throws {
    let catalog = try catalog(#"{ games: [ { file: "Example-*" } ] }"#)
    #expect(catalog.games == [Game(file: "Example-*", title: "Example-*")])
    #expect(catalog.mistakes == [])
  }

  @Test("A mistake in a key keeps the game", arguments: [
    (#"box: "big""#, #""box" must be "fat" or "slim""#),
    (#"box: 1"#, #""box" must be "fat" or "slim""#),
    (#"region: "JP""#, #""region" must be "US" or "EU""#),
    (#"region: ["US", "EU"]"#, #""region" must be "US" or "EU""#),
    (#"region: """#, #""region" must be "US" or "EU""#),
    (#"year: "2024""#, #""year" must be a number"#),
    (#"author: ["A", "B"]"#, #""author" must be a text between quotes"#),
    (#"cover: true"#, #""cover" must be a text between quotes"#),
    (#"page: "example.org""#, #""page" must be a web address, like https://…"#),
    (#"page: "file:///Applications""#, #""page" must be a web address, like https://…"#),
    (#"page: """#, #""page" must be a web address, like https://…"#),
  ])
  func wrongKey(key: String, mistake: String) throws {
    let catalog = try catalog(#"{ games: [ { file: "A.zip" }, { file: "B.zip", title: "Bee", \#(key) } ] }"#)
    #expect(catalog.games == [Game(file: "A.zip", title: "A"), Game(file: "B.zip", title: "Bee")])
    #expect(catalog.mistakes == ["Game 2 of Mine.json, “Bee”: \(mistake)."])
  }

  @Test("Without its file a game is not on the shelf, and the others are", arguments: [
    (#"{ title: "Bee" }"#, #", “Bee”: "file" is missing"#),
    (#"{ File: "B.zip" }"#, #": "file" is missing"#),
    (#"{ file: null }"#, #": "file" is missing"#),
    (#"{ file: 2 }"#, #": "file" must be a text between quotes"#),
    (#"{ file: "B" }"#, #": "file" must end with .sms or .zip"#),
    (#"{ file: "" }"#, #": "file" must end with .sms or .zip"#),
    (#""B.zip""#, #": it must look like this: { file: "Example.zip" }"#),
    (#"null"#, #": it must look like this: { file: "Example.zip" }"#),
  ])
  func noFile(block: String, mistake: String) throws {
    let catalog = try catalog(#"{ games: [ { file: "A.zip" }, \#(block), { file: "C.sms" } ] }"#)
    #expect(catalog.games.map(\.title) == ["A", "C"])
    #expect(catalog.mistakes == ["Game 2 of Mine.json\(mistake)."])
  }

  @Test("Two mistakes in one game")
  func twoMistakes() throws {
    let catalog = try catalog(#"{ games: [ { file: "A.zip", box: "big", year: "old" } ] }"#)
    #expect(catalog.games.count == 1)
    #expect(catalog.mistakes.count == 2)
  }

  @Test("A mistake that stops the reader says where", arguments: [
    ("{\n  games: [\n    { file: \"A.zip\" }\n    { file: \"B.zip\" },\n  ],\n}",
     "Line 4, column 5 of Mine.json: a comma or a quote is missing before “{”."),
    ("{\r\n  games: [\r\n    { file: \"Yōkai.zip\" title: \"A\" },\r\n  ],\r\n}",
     "Line 3, column 25 of Mine.json: a comma or a quote is missing before “t”."),
    ("{\n  games: [\n    { file: \"A.zip },\n    { file: \"B.zip\" },\n  ],\n}",
     "Line 4, column 14 of Mine.json: a comma or a quote is missing before “B”."),
    ("{\n  games: [\n    { file: “A.zip” },\n  ],\n}",
     "Line 3, column 13 of Mine.json: the quotes must be straight, \"like this\"."),
    ("{ games: [ { file = \"A.zip\" } ] }",
     "Line 1, column 19 of Mine.json: “=” is not expected here."),
    ("{\n  games: [\n    { file: \"A.zip\" },\n",
     "Mine.json ends too early: a quote, a bracket, a brace or a comment is not closed."),
    ("{ games: [ /* A.zip ] }",
     "Mine.json ends too early: a quote, a bracket, a brace or a comment is not closed."),
    ("",
     "Mine.json ends too early: a quote, a bracket, a brace or a comment is not closed."),
    ("[ { file: \"A.zip\" } ]", "The list of games is missing in Mine.json: { games: [ … ] }."),
    ("{ game: [ { file: \"A.zip\" } ] }", "The list of games is missing in Mine.json: { games: [ … ] }."),
    ("{ games: { file: \"A.zip\" } }", "The list of games is missing in Mine.json: { games: [ … ] }."),
  ])
  func unreadable(text: String, mistake: String) {
    #expect(throws: Catalog.Unreadable(mistake: mistake)) { try catalog(text) }
  }

  @Test("A text that is not in UTF-8 says so")
  func encoding() {
    #expect(throws: Catalog.Unreadable(mistake: "The text of Mine.json must be saved in UTF-8.")) {
      try Catalog("{ games: [ { file: \"Café.zip\" } ] }".data(using: .isoLatin1)!,
                  at: URL(filePath: "/Games/Mine.json"))
    }
  }

  @Test("The mark that some editors put at the start of a text in UTF-8 changes nothing")
  func byteOrderMark() throws {
    #expect(try catalog("\u{FEFF}{ games: [ { file: \"A.zip\" } ] }").games.count == 1)
    let mistake = "Line 2, column 10 of Mine.json: “=” is not expected here."
    #expect(throws: Catalog.Unreadable(mistake: mistake)) {
      try catalog("\u{FEFF}{\n  games  = [] }")
    }
  }
}
