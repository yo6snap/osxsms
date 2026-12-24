// SPDX-FileCopyrightText: 2026 Olivier Parra
// SPDX-FileContributor: Claude (Anthropic)
// SPDX-License-Identifier: MIT

import Foundation
import Testing

struct GameFileTests {
  @Test("A star stands for the last version")
  func lastVersion() {
    let names = ["Example-1.9.zip", "Example-1.10.zip", "Example-1.2.zip", "Example.png", "Other-2.0.zip"]
    #expect(GameFile.last("Example-*.zip", among: names) == "Example-1.10.zip")
    #expect(GameFile.last("Example*", among: names) == "Example-1.10.zip")
    #expect(GameFile.last("*", among: names) == "Other-2.0.zip")
    #expect(GameFile.last("Example-1.2.zip", among: names) == "Example-1.2.zip")
    #expect(GameFile.last("Example-3*", among: names) == nil)
  }

  @Test("The case and the way to write an accent do not matter")
  func sameName() {
    let name = "Bara Burū.ZIP".decomposedStringWithCanonicalMapping
    #expect(GameFile.last("bara burū.zip".precomposedStringWithCanonicalMapping, among: [name]) == name)
    #expect(GameFile.last("Bara BURŪ*", among: [name]) == name)
    #expect(GameFile.last("Bara Buru.zip", among: [name]) == nil)
  }

  @Test("Only the star is special")
  func otherSigns() {
    #expect(GameFile.last("Example (USA) [!].sms", among: ["Example (USA) [!].sms"]) != nil)
    #expect(GameFile.last("Example?.sms", among: ["Example1.sms"]) == nil)
    #expect(GameFile.last("A.B.sms", among: ["A-B.sms"]) == nil)
    #expect(GameFile.last("ample.sms", among: ["Example.sms"]) == nil)
  }

  @Test("A star finds neither a picture nor a hidden file")
  func onlyGames() {
    #expect(GameFile.last("*", among: ["Example.png", "catalog.json", "._Example.zip", ".zip"]) == nil)
  }

  @Test("A folder that is not there has no game")
  func noFolder() {
    #expect(GameFile.find(URL(filePath: "/nowhere/*")) == nil)
    #expect(GameFile.find(URL(filePath: "/nowhere/Example.zip")) == nil)
  }

  @Test("A game is found in its folder, with a star or without")
  func find() throws {
    let folder = URL.temporaryDirectory.appending(path: UUID().uuidString)
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: folder) }
    for name in ["Example (USA) [!].sms", "Other-1.9.zip", "Other-1.10.zip"] {
      try Data().write(to: folder.appending(path: name))
    }
    #expect(GameFile.find(folder.appending(path: "Example (USA) [!].sms"))?.lastPathComponent
              == "Example (USA) [!].sms")
    #expect(GameFile.find(folder.appending(path: "Other-*.zip"))?.path
              == folder.appending(path: "Other-1.10.zip").path)
    #expect(GameFile.find(folder.appending(path: "Other-2.0.zip")) == nil)
  }

  @Test("Only a star needs the list of the folder")
  func closedFolder() throws {
    let folder = URL.temporaryDirectory.appending(path: UUID().uuidString)
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: folder) }
    try Data().write(to: folder.appending(path: "A.zip"))
    try FileManager.default.setAttributes([.posixPermissions: 0o300], ofItemAtPath: folder.path)
    #expect(GameFile.find(folder.appending(path: "A.zip")) != nil)
    #expect(GameFile.find(folder.appending(path: "A*.zip")) == nil)
    try FileManager.default.setAttributes([.posixPermissions: 0o700], ofItemAtPath: folder.path)
  }

  @Test("A path starts from the folder, from the home folder, or from the root of the disk", arguments: [
    ("A.zip", "/Games/My Shelf/A.zip"), ("USA/A.zip", "/Games/My Shelf/USA/A.zip"),
    ("../A.zip", "/Games/A.zip"), ("/Other/A.zip", "/Other/A.zip"), ("", "/Games/My Shelf"),
    ("Bara Burū-*.zip", "/Games/My Shelf/Bara Burū-*.zip"),
    ("100% #1?.zip", "/Games/My Shelf/100% #1?.zip"),
    ("~/A.zip", FileManager.default.homeDirectoryForCurrentUser.path + "/A.zip"),
  ])
  func paths(text: String, path: String) {
    #expect(URL.file(text, from: URL(filePath: "/Games/My Shelf")).path == path)
  }

  @Test("In a message, the home folder is a tilde")
  func short() {
    let home = FileManager.default.homeDirectoryForCurrentUser
    #expect(home.appending(path: "Games/A.zip").short == "~/Games/A.zip")
    #expect(URL(filePath: "/Games/A.zip").short == "/Games/A.zip")
  }
}
