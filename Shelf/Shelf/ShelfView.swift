// SPDX-FileCopyrightText: 2021 Olivier Parra
// SPDX-FileContributor: Claude (Anthropic)
// SPDX-License-Identifier: MIT

import Carbon.HIToolbox  // the names of the keys
import SwiftUI

/// The shelf on the screen: the mouse, the trackpad and the keys go to the model, and its answer to the
/// renderer.
struct ShelfView: NSViewRepresentable {
  let games: [Game]
  let covers: [Cover]
  let lighting: Lighting
  let play: (Game) -> Void
  let putBack: () -> Void

  func makeNSView(context: Context) -> InputView {
    InputView()
  }

  func updateNSView(_ view: InputView, context: Context) {
    view.play = play
    view.putBack = putBack
    view.renderer.lighting = lighting
    view.show(games, covers)
  }

  /// SwiftUI gestures are not enough here: on macOS 27, `magnification.exclusively(before: drag)` blocks
  /// the drag, and a pinch cancels a drag in progress without calling `onEnded`. NSView events have no
  /// such arbitration, so rotating and zooming can happen at the same time.
  final class InputView: NSView {
    var play: (Game) -> Void = { _ in }
    var putBack: () -> Void = {}

    private var model = ShelfModel(games: [])
    let renderer = SceneKitRenderer()

    private var asked: (games: [Game], covers: [Cover]) = ([], [])
    private var isReady = false  // the covers of this list are made, and it is not on the shelf yet
    private var loading: Task<Void, Never>?

    private var startPoint = CGPoint.zero
    private var startAngle: Double?  // nil until the pointer really moves: a click is not a drag
    private var startDistance = 1.0
    private var pinch = 1.0

    init() {
      super.init(frame: .zero)
      renderer.view.frame = bounds
      renderer.view.autoresizingMask = [.width, .height]
      addSubview(renderer.view)
    }

    required init?(coder: NSCoder) {
      fatalError("not made from a file")
    }

    /// The shelf does not change until the covers of the new list are made, and until no box moves.
    func show(_ games: [Game], _ covers: [Cover]) {
      guard games != asked.games || covers != asked.covers else { return }
      asked = (games, covers)
      isReady = false
      loading?.cancel()
      loading = Task {
        await renderer.prepare(covers)
        if !Task.isCancelled {
          isReady = true
          replace()
        }
      }
    }

    private func replace() {
      guard isReady && !model.isMoving else { return }
      isReady = false
      model = model.with(asked.games)
      renderer.show(model, covers: asked.covers)
    }

    /// The events stay here, whatever the view of the renderer would do with them.
    override func hitTest(_ point: NSPoint) -> NSView? {
      super.hitTest(point) == nil ? nil : self
    }

    override var acceptsFirstResponder: Bool { true }

    override func viewDidMoveToWindow() {
      window?.makeFirstResponder(self)
    }

    /// Escape puts the box back, like a click elsewhere. The one that left the game does not count: the
    /// player still holds the key when the shelf comes to the front, and it repeats.
    override func keyDown(with event: NSEvent) {
      if event.keyCode == kVK_Escape {
        if !event.isARepeat {
          click(on: nil)
        }
      } else {
        super.keyDown(with: event)
      }
    }

    override func mouseDown(with event: NSEvent) {
      startPoint = convert(event.locationInWindow, from: nil)
      startAngle = nil
    }

    override func mouseDragged(with event: NSEvent) {
      let drag = convert(event.locationInWindow, from: nil).x - startPoint.x
      if drag.magnitude > 1 && startAngle == nil {
        startAngle = model.camera.angle
      }
      if let startAngle {
        model.camera.turn(from: startAngle, by: drag / bounds.width)
        renderer.look(from: model.camera)
      }
    }

    override func mouseUp(with event: NSEvent) {
      if startAngle == nil {
        click(on: renderer.box(under: startPoint))
      }
      startAngle = nil
    }

    override func magnify(with event: NSEvent) {
      if event.phase.contains(.began) {
        startDistance = model.camera.distance
        pinch = 1
      }
      pinch = max(0.01, pinch + event.magnification)
      model.camera.zoom(from: startDistance, by: pinch)
      renderer.look(from: model.camera)
    }

    /// The wheel zooms too: away from the player, the shelf comes closer, whatever the direction that macOS
    /// gives to the scrolling. A trackpad counts in points, ten for a line.
    override func scrollWheel(with event: NSEvent) {
      let away = event.isDirectionInvertedFromDevice ? -event.scrollingDeltaY : event.scrollingDeltaY
      model.camera.zoom(byLines: event.hasPreciseScrollingDeltas ? away / 10 : away)
      renderer.look(from: model.camera)
    }

    private func click(on box: Int?) {
      switch model.click(on: box) {
      case .nothing: break
      case .takeOut(let box): renderer.takeOut(box) { [weak self] in self?.arrived() }
      case .putBack(let box):
        putBack()
        renderer.putBack(box) { [weak self] in self?.arrived() }
      case .play(let box): play(model.games[box])
      }
    }

    private func arrived() {
      model.arrived()
      replace()
    }
  }
}
