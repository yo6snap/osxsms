//
//  ContentView.swift
//  osxsms Shelf
//
//  Created by Olivier PARRA on 03/05/2021.
//  SPDX-FileCopyrightText: 2021 Olivier Parra
//  SPDX-FileContributor: Claude (Anthropic)
//  SPDX-License-Identifier: MIT
//

import SwiftUI

struct ContentView: View {
  let library: Library
  @AppStorage("Lighting") private var lighting = Lighting()

  var body: some View {
    ShelfView(games: library.games, covers: library.covers, lighting: lighting,
              play: { library.play($0) }, putBack: library.putBack)
      .frame(minWidth: 320, minHeight: 200)
      .overlay(alignment: .bottom) {
        if let message = library.message {
          MessageLine(message: message, perform: library.perform)
        }
      }
      .navigationTitle(library.file?.lastPathComponent ?? "osxsms Shelf")
      .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
        library.read()
      }
  }
}

/// It stays quiet: gray letters on the black of the shelf.
private struct MessageLine: View {
  let message: Message
  let perform: (Message.Action) -> Void

  var body: some View {
    ViewThatFits(in: .horizontal) {
      HStack(spacing: 16) {
        text
        buttons
      }
      VStack(spacing: 8) {
        text
        HStack(spacing: 16) { buttons }
      }
    }
    .multilineTextAlignment(.center)
    .padding()
  }

  private var text: some View {
    Text(message.text)
      .foregroundStyle(Color(white: 0.6))
  }

  private var buttons: some View {
    ForEach(message.actions, id: \.self) { action in
      Button(action.title) { perform(action) }
        .buttonStyle(.plain)
        .underline()
        .foregroundStyle(Color(white: 0.85))
    }
  }
}

struct ContentView_Previews: PreviewProvider {
    static var previews: some View {
        ContentView(library: Library())
    }
}
