// SPDX-FileCopyrightText: 2021 Olivier Parra
// SPDX-FileContributor: Claude (Anthropic)
// SPDX-License-Identifier: MIT

import Foundation

/// The two boxes of the console, in meters. Their names are the ones of the catalog, and of the meshes.
enum Box: String, Decodable {
  case fat   // for a cartridge
  case slim  // for a card

  static let width = 0.129
  static let height = 0.178
  var thickness: Double { self == .fat ? 0.026 : 0.013 }
}

/// The rules of the shelf: where the boxes stand, which one came forward, what a click does. They know
/// nothing about 3D (ADR 0008), so they are tested without a window.
struct ShelfModel {
  /// How far a box comes, in meters, and how long it takes, in seconds.
  static let outDistance = 0.5
  static let moveDuration = 2.0

  let games: [Game]

  /// The middle of each box, in meters. The boxes touch, and the row is centered on 0.
  let places: [Double]

  enum State: Equatable {
    case row
    case comingOut(Int)
    case out(Int)
    case goingBack(Int)
  }
  private(set) var state = State.row

  var camera = Camera()

  init(games: [Game]) {
    self.games = games
    var x = -games.reduce(0) { $0 + $1.box.thickness } / 2
    places = games.map { game in
      defer { x += game.box.thickness }
      return x + game.box.thickness / 2
    }
  }

  /// The same shelf with another list, when no box moves. The box that came forward stays there if its game
  /// is still in the list.
  func with(_ games: [Game]) -> ShelfModel {
    var shelf = ShelfModel(games: games)
    shelf.camera = camera
    if let out {
      let game = self.games[out]
      let same = games.firstIndex {
        $0.file == game.file && $0.title == game.title && $0.region == game.region
      }
      shelf.state = same.map { .out($0) } ?? .row
    }
    return shelf
  }

  /// The box that came forward.
  var out: Int? {
    if case .out(let box) = state { box } else { nil }
  }

  var isMoving: Bool {
    switch state {
    case .comingOut, .goingBack: true
    case .row, .out: false
    }
  }

  enum Answer: Equatable {
    case nothing
    case takeOut(Int)
    case putBack(Int)
    case play(Int)
  }

  /// A click on a box, or elsewhere. Nothing answers while a box moves.
  mutating func click(on box: Int?) -> Answer {
    switch state {
    case .row:
      guard let box else { return .nothing }
      state = .comingOut(box)
      return .takeOut(box)
    case .out(let out):
      if box == out { return .play(out) }
      state = .goingBack(out)
      return .putBack(out)
    case .comingOut, .goingBack:
      return .nothing
    }
  }

  /// The box that was moving is there.
  mutating func arrived() {
    switch state {
    case .comingOut(let box): state = .out(box)
    case .goingBack: state = .row
    case .row, .out: break
    }
  }
}

/// The camera turns around what it looks at: the middle of the row, or the box that came forward.
struct Camera: Equatable {
  static let angles = -Double.pi / 2 ... Double.pi / 2
  static let distances = 0.3 ... 2.0

  private(set) var angle = 0.0     // in radians, 0 in front of the spines
  private(set) var distance = 1.0  // in meters

  /// A drag over a tenth of the view, `drag` = 0.1, makes half a turn from where it started.
  mutating func turn(from start: Double, by drag: Double) {
    angle = min(max(start - drag / 0.1 * .pi, Self.angles.lowerBound), Self.angles.upperBound)
  }

  /// Fingers twice as far apart, `pinch` = 2, bring the camera twice as close as where it started.
  mutating func zoom(from start: Double, by pinch: Double) {
    distance = min(max(start / pinch, Self.distances.lowerBound), Self.distances.upperBound)
  }

  /// Each line of the mouse wheel brings the camera a tenth closer.
  mutating func zoom(byLines lines: Double) {
    zoom(from: distance, by: pow(1.1, lines))
  }
}
