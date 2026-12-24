// SPDX-FileCopyrightText: 2026 Olivier Parra
// SPDX-FileContributor: Claude (Anthropic)
// SPDX-License-Identifier: MIT

import Testing

struct LightingTests {
  @Test("Each slider has its own number, which starts inside its range")
  func sliders() {
    var light = Lighting()
    for (i, slider) in Lighting.sliders.enumerated() {
      #expect(slider.range.contains(light[keyPath: slider.value]))
      light[keyPath: slider.value] = Double(i) / 10
    }
    #expect(Lighting.sliders.map { light[keyPath: $0.value] } == [0, 0.1, 0.2, 0.3, 0.4, 0.5, 0.6, 0.7])
    #expect(light.reflectionEnd == 0.7)
  }

  @Test("The setting keeps every number")
  func setting() {
    var light = Lighting()
    light.topSpotAngle = 1.0 / 3
    light.reflectionEnd = 1
    #expect(Lighting(rawValue: light.rawValue) == light && light != Lighting())
    #expect(Lighting().rawValue == "150.0 1.0 0.0 23.0 2.0 0.03 0.0 0.11")
  }

  @Test("A setting that makes no sense gives the light of the app", arguments: [
    "", "150 1 0 23 2 0.03 0", "150 1 0 23 2 0.03 0 0.11 1", "150 1 0 23 2 0.03 0 x",
    "150 1 0 91 2 0.03 0 0.11", "150 1 0 nan 2 0.03 0 0.11",
  ])
  func nonsense(text: String) {
    #expect(Lighting(rawValue: text) == nil)
  }
}
