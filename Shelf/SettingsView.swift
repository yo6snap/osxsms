// SPDX-FileCopyrightText: 2026 Olivier Parra
// SPDX-FileContributor: Claude (Anthropic)
// SPDX-License-Identifier: MIT

import SwiftUI
import UniformTypeIdentifiers

/// The settings of the app: the emulator, and nothing else.
struct SettingsView: View {
  @AppStorage("Emulator") private var path = ""
  @State private var cores: [Emulator] = []

  var body: some View {
    Form {
      LabeledContent("Emulator:") {
        HStack {
          Picker("Emulator", selection: $path) {
            ForEach(choices, id: \.path) { Text($0.title) }
          }
          .labelsHidden()
          Button("Other…") { chooseAnother() }
        }
      }
      Text("If RetroArch is on this Mac, the list has its cores for the Master System.")
        .font(.callout)
        .foregroundStyle(.secondary)
    }
    .padding()
    .fixedSize()
    .onAppear { cores = Emulator.cores() }
  }

  /// The one of the player is there, even if it came from somewhere else.
  private var choices: [Emulator] {
    let list = [.osxsms] + cores
    let chosen = Emulator(path: path)
    return list.contains(chosen) ? list : list + [chosen]
  }

  private func chooseAnother() {
    let panel = NSOpenPanel()
    panel.message = "Choose an app that opens Master System games, or a core of RetroArch."
    panel.allowedContentTypes = [.application] + [UTType(filenameExtension: "dylib")].compactMap { $0 }
    panel.directoryURL = .applicationDirectory
    if panel.runModal() == .OK, let file = panel.url {
      path = file.path
    }
  }
}

private extension Emulator {
  var title: String {
    if case .core = self { "\(name), in RetroArch" } else { name }
  }
}
