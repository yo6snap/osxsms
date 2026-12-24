// SPDX-FileCopyrightText: 2026 Olivier Parra
// SPDX-FileContributor: Claude (Anthropic)
// SPDX-License-Identifier: MIT

import SwiftUI

/// The window of the shelf. It covers the screen, on black, and stays in the same Space: the full screen of
/// macOS has a Space of its own, and the game would slide in from the side. View > Exit Full Screen makes it
/// an ordinary window, and the app remembers what the player chose.
///
/// The window of SwiftUI cannot do this: without a title bar, it no longer takes the keys.
final class ShelfWindow: NSWindow {
  private static let frameName = "Shelf"
  private let settings: UserDefaults
  private var coversScreen: Bool

  init(_ shelf: some View, settings: UserDefaults = .standard) {
    self.settings = settings
    settings.register(defaults: ["FullScreen": true])
    coversScreen = settings.bool(forKey: "FullScreen")
    super.init(contentRect: .zero, styleMask: .borderless, backing: .buffered, defer: true)
    isReleasedWhenClosed = false
    backgroundColor = .black
    animationBehavior = .none
    collectionBehavior = [.moveToActiveSpace, .fullScreenPrimary, .fullScreenDisallowsTiling]
    contentView = NSHostingView(rootView: shelf)
    takePlace()
    NotificationCenter.default.addObserver(
      self, selector: #selector(screensDidChange),
      name: NSApplication.didChangeScreenParametersNotification, object: nil)
  }

  override var canBecomeKey: Bool { true }
  override var canBecomeMain: Bool { true }

  /// The menu and the green button. macOS does nothing here: this is our own full screen, without its Space.
  override func toggleFullScreen(_ sender: Any?) {
    coversScreen.toggle()
    settings.set(coversScreen, forKey: "FullScreen")
    takePlace()
  }

  /// The app quits with the shelf, even if its settings are open.
  override func close() {
    super.close()
    NSApp.terminate(nil)
  }

  private func takePlace() {
    let keyboard = firstResponder  // the window takes it away from its view when its style changes
    if coversScreen {
      setFrameAutosaveName("")  // the frame of the ordinary window stays in the settings as it is
      styleMask = .borderless
      coverScreen()
      NSApp.presentationOptions = [.autoHideDock, .autoHideMenuBar]
    } else {
      styleMask = [.titled, .closable, .miniaturizable, .resizable]
      if !setFrameUsingName(Self.frameName) {
        setContentSize(NSSize(width: 900, height: 450))
        center()
      }
      setFrameAutosaveName(Self.frameName)
      NSApp.presentationOptions = []
    }
    makeFirstResponder(keyboard)
  }

  /// A window that is not on a screen yet goes to the one of the player.
  private func coverScreen() {
    if let screen = screen ?? .main {
      setFrame(screen.frame, display: true)
    }
  }

  @objc private func screensDidChange() {
    if coversScreen {
      coverScreen()
    }
  }
}
