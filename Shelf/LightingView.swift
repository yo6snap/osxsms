// SPDX-FileCopyrightText: 2021 Olivier Parra
// SPDX-FileContributor: Claude (Anthropic)
// SPDX-License-Identifier: MIT

import SwiftUI

/// View > Lighting…: the shelf follows each slider at once, and the app remembers them.
struct LightingView: View {
  @AppStorage("Lighting") private var lighting = Lighting()

  var body: some View {
    Grid(alignment: .leading) {
      ForEach(Lighting.sliders, id: \.title) { slider in
        GridRow {
          Text(slider.title)
          Slider(value: $lighting[dynamicMember: slider.value], in: slider.range)
            .frame(width: 240)
          Text(lighting[keyPath: slider.value], format: .number.precision(.significantDigits(1...3)))
            .monospacedDigit()
            .frame(width: 44, alignment: .trailing)
        }
      }
      Button("Reset") { UserDefaults.standard.removeObject(forKey: "Lighting") }
        .disabled(lighting == Lighting())
    }
    .padding()
    .fixedSize()
    .preferredColorScheme(.dark)  // it stands on the black of the shelf
  }
}
