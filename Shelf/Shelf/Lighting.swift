// SPDX-FileCopyrightText: 2021 Olivier Parra
// SPDX-FileContributor: Claude (Anthropic)
// SPDX-License-Identifier: MIT

import Foundation

/// The light of the shelf. Its numbers were found by eye.
struct Lighting: Equatable {
  var frontSpot = 150.0
  var topSpotHeight = 1.0    // in meters, above the camera
  var topSpotReach = 0.0     // in meters, 0 for no limit
  var topSpotAngle = 23.0    // in degrees
  var shininess = 2.0        // of the boxes
  var reflectivity = 0.03    // of the floor
  var reflectionStart = 0.0  // in meters: where the reflection starts to fade
  var reflectionEnd = 0.11   // in meters: where it is gone

  /// One slider for each number.
  struct Slider {
    let title: String
    let value: WritableKeyPath<Lighting, Double>
    let range: ClosedRange<Double>
  }

  static var sliders: [Slider] {
    [
      Slider(title: "Front Spot Intensity", value: \.frontSpot, range: 0...1000),
      Slider(title: "Top Spot Height", value: \.topSpotHeight, range: 0...10),
      Slider(title: "Top Spot Reach", value: \.topSpotReach, range: 0...10),
      Slider(title: "Top Spot Angle", value: \.topSpotAngle, range: 0...90),
      Slider(title: "Box Shininess", value: \.shininess, range: 0...20),
      Slider(title: "Floor Reflectivity", value: \.reflectivity, range: 0...1),
      Slider(title: "Reflection Falloff Start", value: \.reflectionStart, range: 0...1),
      Slider(title: "Reflection Falloff End", value: \.reflectionEnd, range: 0...1),
    ]
  }
}

/// The setting `Lighting`: the numbers of the sliders, in their order.
extension Lighting: RawRepresentable {
  init?(rawValue: String) {
    let numbers = rawValue.split(separator: " ").compactMap { Double($0) }
    let sliders = Self.sliders
    guard numbers.count == sliders.count, zip(sliders, numbers).allSatisfy({ $0.range.contains($1) }) else {
      return nil
    }
    self.init()
    for (slider, number) in zip(sliders, numbers) {
      self[keyPath: slider.value] = number
    }
  }

  var rawValue: String {
    Self.sliders.map { "\(self[keyPath: $0.value])" }.joined(separator: " ")
  }
}
