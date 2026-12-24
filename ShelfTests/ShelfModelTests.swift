// SPDX-FileCopyrightText: 2026 Olivier Parra
// SPDX-FileContributor: Claude (Anthropic)
// SPDX-License-Identifier: MIT

import Testing

struct ShelfModelTests {
  /// Games named 0, 1, 2…
  private func shelf(_ boxes: Box...) -> ShelfModel {
    ShelfModel(games: boxes.enumerated().map { Game(file: "\($0).zip", title: "\($0)", box: $1) })
  }

  @Test("The boxes touch, and the row is centered")
  func places() {
    let boxes: [Box] = [.fat, .slim, .slim, .fat, .fat]
    let shelf = shelf(.fat, .slim, .slim, .fat, .fat)
    let left = zip(shelf.places, boxes).map { $0 - $1.thickness / 2 }
    let right = zip(shelf.places, boxes).map { $0 + $1.thickness / 2 }
    for i in 1..<boxes.count {
      #expect(abs(left[i] - right[i - 1]) < 1e-9)
    }
    #expect(abs(left[0] + right[4]) < 1e-9)
    #expect(self.shelf(.slim).places == [0])
    #expect(self.shelf().places == [])
  }

  @Test("A click takes a box out, a second one plays it, a click elsewhere puts it back")
  func clicks() {
    var shelf = self.shelf(.fat, .slim, .fat)
    #expect(shelf.click(on: nil) == .nothing)
    #expect(shelf.click(on: 1) == .takeOut(1))
    shelf.arrived()
    #expect(shelf.state == .out(1))
    #expect(shelf.click(on: 1) == .play(1))
    #expect(shelf.click(on: 1) == .play(1))
    #expect(shelf.click(on: nil) == .putBack(1))
    shelf.arrived()
    #expect(shelf.state == .row)
  }

  @Test("A click on another box only puts the first one back")
  func anotherBox() {
    var shelf = self.shelf(.fat, .slim, .fat)
    _ = shelf.click(on: 0)
    shelf.arrived()
    #expect(shelf.click(on: 2) == .putBack(0))
    shelf.arrived()
    #expect(shelf.click(on: 2) == .takeOut(2))
  }

  @Test("Nothing answers while a box moves")
  func moving() {
    var shelf = self.shelf(.fat, .slim)
    _ = shelf.click(on: 0)
    for box in [0, 1, nil] {
      #expect(shelf.click(on: box) == .nothing)
    }
    #expect(shelf.state == .comingOut(0))
    shelf.arrived()
    _ = shelf.click(on: nil)
    for box in [0, 1, nil] {
      #expect(shelf.click(on: box) == .nothing)
    }
    #expect(shelf.state == .goingBack(0))
  }

  @Test("In a new list, the box that came forward stays there if its game does")
  func anotherList() {
    var shelf = self.shelf(.fat, .slim, .fat)
    shelf.camera.turn(from: 0, by: 0.02)
    _ = shelf.click(on: 1)
    #expect(shelf.isMoving && shelf.out == nil)
    shelf.arrived()
    #expect(!shelf.isMoving && shelf.out == 1)

    let more = shelf.with([Game(file: "new.zip", title: "New")] + shelf.games)
    #expect(more.out == 2 && more.camera == shelf.camera)
    #expect(more.games.count == 4 && more.places.count == 4)

    let without = shelf.with([shelf.games[0], shelf.games[2]])
    #expect(without.state == .row && without.camera == shelf.camera)
    #expect(shelf.with([]).state == .row)
  }

  @Test("The file, the title and the region tell a box from another", arguments: [
    [Game(file: "A.zip", title: "A"), Game(file: "B.zip", title: "A")],
    [Game(file: "A.zip", title: "West"), Game(file: "A.zip", title: "East")],
    [Game(file: "A.zip", title: "A"), Game(file: "A.zip", title: "A", region: .eu)],
  ])
  func twins(twice: [Game]) {
    var shelf = ShelfModel(games: twice)
    _ = shelf.click(on: 1)
    shelf.arrived()
    #expect(shelf.with(twice).out == 1)
    #expect(shelf.with(twice.reversed()).out == 0)
  }
}

struct CameraTests {
  @Test("A drag over a tenth of the view makes half a turn, from edge to edge at most")
  func turn() {
    var camera = Camera()
    camera.turn(from: .pi / 2, by: 0.1)
    #expect(abs(camera.angle + .pi / 2) < 1e-9)
    camera.turn(from: 0.2, by: 0)
    #expect(camera.angle == 0.2)
    camera.turn(from: 0, by: -0.4)
    #expect(camera.angle == .pi / 2)
    camera.turn(from: 0, by: 0.4)
    #expect(camera.angle == -.pi / 2)
  }

  @Test("Fingers twice as far apart bring the camera twice as close, between 0.3 and 2 meters")
  func zoom() {
    var camera = Camera()
    camera.zoom(from: 1, by: 2)
    #expect(camera.distance == 0.5)
    camera.zoom(from: 1, by: 100)
    #expect(camera.distance == 0.3)
    camera.zoom(from: 1, by: 0.01)
    #expect(camera.distance == 2)
  }

  @Test("The wheel zooms from where the camera is, and comes back with as many lines")
  func wheel() {
    var camera = Camera()
    camera.zoom(byLines: 2)
    #expect(abs(camera.distance - 1 / 1.21) < 1e-9)
    camera.zoom(byLines: -1)
    camera.zoom(byLines: -1)
    #expect(abs(camera.distance - 1) < 1e-9)
    camera.zoom(byLines: 1000)
    #expect(camera.distance == 0.3)
    camera.zoom(byLines: -1000)
    #expect(camera.distance == 2)
  }
}
