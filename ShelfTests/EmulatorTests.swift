// SPDX-FileCopyrightText: 2026 Olivier Parra
// SPDX-FileContributor: Claude (Anthropic)
// SPDX-License-Identifier: MIT

import AppKit
import Testing

/// The door between the shelf and the emulator. A tiny application plays the part of the emulator, and writes
/// what it gets: see Tests/emulator_stub.m.
@MainActor
final class EmulatorTests {
  private let folder = URL.temporaryDirectory.appending(path: UUID().uuidString)
  private var stub: URL { folder.appending(path: "Stub.app") }

  init() throws {
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
  }

  deinit {
    let stub = folder.appending(path: "Stub.app").path
    if FileManager.default.fileExists(atPath: stub) {
      // macOS keeps a list of the applications that it opens: this one leaves it
      let services = "/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework"
      let tool = URL(filePath: services + "/Support/lsregister")
      try? Process.run(tool, arguments: ["-u", stub]).waitUntilExit()
    }
    try? FileManager.default.removeItem(at: folder)
  }

  private func write(_ data: Data, to path: String) throws {
    let file = folder.appending(path: path)
    let folder = file.deletingLastPathComponent()
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    try data.write(to: file)
  }

  private func write(_ text: String, to path: String) throws {
    try write(Data(text.utf8), to: path)
  }

  private func buildStub() throws {
    let plist: [String: Any] = [
      "CFBundleIdentifier": folder.lastPathComponent, "CFBundleExecutable": "Stub",
      "CFBundlePackageType": "APPL", "LSBackgroundOnly": true,
    ]
    try write(PropertyListSerialization.data(fromPropertyList: plist, format: .xml, options: 0),
              to: "Stub.app/Contents/Info.plist")
    try write("", to: "Stub.app/Contents/MacOS/Stub")
    let tests = URL(filePath: #filePath).deletingLastPathComponent().appending(path: "../Tests")
    let clang = try Process.run(URL(filePath: "/usr/bin/xcrun"), arguments: [
      "clang", "-fobjc-arc", "-Wall", "-Werror", "-framework", "Cocoa",
      tests.appending(path: "emulator_stub.m").path, "-o", stub.appending(path: "Contents/MacOS/Stub").path,
    ])
    clang.waitUntilExit()
    try #require(clang.terminationStatus == 0)
  }

  /// What the stub got: its process, the name of the file, and the rest of its command line.
  private func received(_ count: Int) async throws -> [(process: pid_t, file: String, arguments: [String])] {
    var lines: [[String]] = []
    try await until {
      let text = try? String(contentsOf: folder.appending(path: "Stub.app.txt"), encoding: .utf8)
      lines = (text ?? "").split(separator: "\n").map { $0.split(separator: "\t").map(String.init) }
      return lines.count >= count
    }
    return lines.map { (pid_t($0[0])!, URL(filePath: $0[1]).lastPathComponent, Array($0.dropFirst(3))) }
  }

  /// macOS and the stub take their time: 10 seconds are more than enough.
  private func until(_ condition: () -> Bool) async throws {
    for _ in 0..<500 where !condition() {
      try await Task.sleep(for: .milliseconds(20))
    }
    try #require(condition())
  }

  @Test("The emulator gets the game when it is closed, when it runs, and after a crash")
  func door() async throws {
    try buildStub()
    for name in ["A.sms", "B*.zip", "C d.sms"] {
      try write("", to: name)
    }
    let emulator = Emulator.app(stub)
    let running = try await emulator.play(folder.appending(path: "A.sms"))
    let first = try await received(1)[0]
    #expect(first.file == "A.sms" && first.arguments == [])
    try await emulator.play(folder.appending(path: "B*.zip"))
    let second = try await received(2)[1]
    #expect(second.file == "B*.zip" && second.process == first.process)
    kill(first.process, SIGKILL)
    try await until { running.isTerminated }  // macOS knows it a little after the process is gone
    try await emulator.play(folder.appending(path: "C d.sms"))
    let third = try await received(3)[2]
    #expect(third.file == "C d.sms" && third.process != first.process)
    kill(third.process, SIGKILL)
  }

  @Test("The shelf comes back to the front when the emulator crashes, and when it quits")
  func comeBack() async throws {
    try buildStub()
    try write("", to: "A.sms")
    try write(#"{ games: [ { file: "A.sms" } ] }"#, to: "Mine.json")
    let settings = try #require(UserDefaults(suiteName: folder.appending(path: "Settings").path))
    settings.set(stub.path, forKey: "Emulator")
    var comebacks = 0
    let library = Library(settings: settings, comeBack: { comebacks += 1 })
    library.open(folder.appending(path: "Mine.json"))

    library.play(library.games[0])
    let first = try await received(1)[0]
    library.play(library.games[0])
    #expect(try await received(2)[1].process == first.process)
    #expect(comebacks == 0)
    kill(first.process, SIGKILL)
    try await until { comebacks > 0 }

    library.play(library.games[0])
    let second = try await received(3)[2]
    NSRunningApplication(processIdentifier: second.process)?.terminate()
    try await until { comebacks > 1 }
    #expect(comebacks == 2)
  }

  @Test("RetroArch gets the core and the game on its command line too")
  func retroArch() async throws {
    try buildStub()
    try write("", to: "A.sms")
    let core = folder.appending(path: "a_libretro.dylib")
    let game = folder.appending(path: "A.sms")
    try await Emulator.core(core).play(game, retroArch: stub)
    let got = try await received(1)[0]
    #expect(got.file == "A.sms" && got.arguments == ["-L", core.path, game.path])
    kill(got.process, SIGKILL)
  }

  @Test("Without RetroArch, a core says so")
  func noRetroArch() async {
    await #expect(throws: Emulator.NoRetroArch.self) {
      try await Emulator.core(self.folder).play(self.folder, retroArch: nil)
    }
  }

  @Test("The setting is a path: nothing for osxsms, an app, or a core")
  func setting() {
    #expect(Emulator(path: nil) == .osxsms && Emulator(path: "") == .osxsms && Emulator.osxsms.path == "")
    let app = Emulator(path: "/Applications/Some Emulator.app")
    #expect(app == .app(URL(filePath: "/Applications/Some Emulator.app")) && app.name == "Some Emulator")
    #expect(Emulator(path: "/x/y_libretro.dylib") == .core(URL(filePath: "/x/y_libretro.dylib")))
    for emulator in [.osxsms, app, .core(URL(filePath: "/x/y_libretro.dylib"))] as [Emulator] {
      #expect(Emulator(path: emulator.path) == emulator)
    }
  }

  @Test("The list has the cores of RetroArch that play Master System games")
  func cores() throws {
    #expect(Emulator.cores(in: folder) == [])
    let info = [
      "first": "corename = \"Zed\"\r\nsupported_extensions = \"sms|gg|bin\"\r\n",
      "last": "# a note\ncorename=\"Able = 1\"\nsupported_extensions = \"zip|sms\"\n",
      "other": "corename = \"Other\"\nsupported_extensions = \"smsx|gb\"\n",
    ]
    for (name, text) in info {
      try write("", to: "cores/\(name)_libretro.dylib")
      try write(text, to: "info/\(name)_libretro.info")
    }
    try write("", to: "cores/unknown_libretro.dylib")
    let cores = Emulator.cores(in: folder)
    #expect(cores.map(\.name) == ["Able = 1", "Zed"])
    #expect(cores.first?.path.hasSuffix("/cores/last_libretro.dylib") == true)
    let unknown = Emulator.core(folder.appending(path: "cores/unknown_libretro.dylib"))
    #expect(unknown.name == "unknown_libretro.dylib")
  }
}
