//
//  App.swift
//  osxsms Shelf
//
//  Created by Olivier PARRA on 03/05/2021.
//  SPDX-FileCopyrightText: 2021 Olivier Parra
//  SPDX-FileContributor: Claude (Anthropic)
//  SPDX-License-Identifier: MIT
//

import SwiftUI

@main
struct ShelfApp: App {
  @NSApplicationDelegateAdaptor private var delegate: ShelfDelegate

  var body: some Scene {
    Settings {
      SettingsView()
    }
    .commands {
      FileMenu(library: delegate.library)
      ViewMenu(delegate: delegate)
      CommandGroup(replacing: .help) {}  // there is no help yet
    }
    .defaultLaunchBehavior(.suppressed)  // SwiftUI knows no other window, so it would open this one

    UtilityWindow("Lighting", id: "lighting") {
      LightingView()
    }
    .commandsRemoved()  // the View menu has an item for it
    .defaultLaunchBehavior(.suppressed)
    .windowResizability(.contentSize)
  }
}

/// SwiftUI does not make the window of the shelf: see ShelfWindow.
@MainActor
final class ShelfDelegate: NSObject, NSApplicationDelegate {
  let library = Library()
  private(set) lazy var window = ShelfWindow(ContentView(library: library))

  func applicationDidFinishLaunching(_ notification: Notification) {
    window.makeKeyAndOrderFront(nil)
  }
}

private struct FileMenu: Commands {
  let library: Library

  var body: some Commands {
    CommandGroup(replacing: .newItem) {
      Button("New Catalog…") { library.newCatalog() }
        .keyboardShortcut("n")
      Button("Open Catalog…") { library.openCatalog() }
        .keyboardShortcut("o")
      Menu("Open Recent") {
        ForEach(library.recent, id: \.self) { file in
          Button(file.short) { library.open(file) }
        }
        Divider()
        Button("Clear Menu") { library.clearRecent() }
          .disabled(library.recent.count < 2)
      }
      Divider()
      Button("Edit Catalog") { library.editCatalog() }
        .disabled(!library.isThere)
      Button("Show Catalog in Finder") { library.showCatalog() }
        .disabled(!library.isThere)
    }
  }
}

private struct ViewMenu: Commands {
  let delegate: ShelfDelegate
  @AppStorage("FullScreen") private var fullScreen = true
  @Environment(\.openWindow) private var openWindow

  var body: some Commands {
    CommandGroup(after: .sidebar) {
      Button("Lighting…") { openWindow(id: "lighting") }
        .keyboardShortcut("l", modifiers: [.command, .option])
      Divider()
      Button(fullScreen ? "Exit Full Screen" : "Enter Full Screen") { delegate.window.toggleFullScreen(nil) }
        .keyboardShortcut("f", modifiers: [.command, .control])
    }
  }
}
