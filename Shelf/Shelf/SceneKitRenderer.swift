// SPDX-FileCopyrightText: 2021 Olivier Parra
// SPDX-FileContributor: Claude (Anthropic)
// SPDX-License-Identifier: MIT

@preconcurrency import Metal  // it does not say yet that a texture can go from one thread to another
import SceneKit

/// Draws the shelf with SceneKit, and tells which box is under a point. It decides nothing (ADR 0008).
///
/// SceneKit draws on a thread of its own. No code of ours runs there: the main thread moves the nodes, and
/// asks the questions.
@MainActor
final class SceneKitRenderer {
  let view = SCNView()

  private let scene = SCNScene()
  private let meshes: [Box: SCNGeometry] = [.fat: mesh(.fat), .slim: mesh(.slim)]
  private var boxes: [SCNNode] = []
  private var textures: [Cover: MTLTexture] = [:]
  private lazy var queue = view.device!.makeCommandQueue()!

  /// What the camera and the two spots look at. The camera is its child, so it follows.
  private let target = SCNNode()
  private let camera = SCNNode()
  private let frontSpot = SCNNode()
  private let topSpot = SCNNode()
  private let floor = SCNFloor()

  var lighting = Lighting() {
    didSet {
      if lighting != oldValue {
        light()
      }
    }
  }

  init() {
    scene.background.contents = NSColor.black
    scene.rootNode.addChildNode(target)
    let lookAtTarget = SCNLookAtConstraint(target: target)

    // The floor is black: it only shows the reflection of the boxes.
    let black = SCNMaterial()
    black.diffuse.contents = NSColor.black
    floor.materials = [black]
    let floorNode = SCNNode(geometry: floor)
    floorNode.position.y = -Box.height / 2
    scene.rootNode.addChildNode(floorNode)

    let lens = SCNCamera()
    lens.zNear = 0.05
    lens.zFar = 10
    lens.focalLength = 60
    lens.wantsExposureAdaptation = false
    lens.wantsHDR = true
    camera.camera = lens
    camera.constraints = [lookAtTarget]
    target.addChildNode(camera)

    for spot in [frontSpot, topSpot] {
      let light = SCNLight()
      light.type = .spot
      light.color = NSColor.white
      spot.light = light
      spot.constraints = [lookAtTarget]
      camera.addChildNode(spot)
    }

    // The view comes last, because it draws as soon as it has a scene. A camera that still stands on its
    // target cannot look at it, and the light would never come back.
    look(from: Camera())
    light()
    view.antialiasingMode = .multisampling4X
    view.preferredFramesPerSecond = 120  // or what the display gives, and nothing when nothing moves
    view.scene = scene
    view.pointOfView = camera
  }

  /// A mesh of the app, so it is always there.
  private static func mesh(_ box: Box) -> SCNGeometry {
    let url = Bundle.main.url(forResource: box.rawValue, withExtension: "obj")!
    return try! SCNScene(url: url, options: nil).rootNode.childNodes[0].geometry!
  }

  /// Makes the covers that are not there yet, eight at a time: neither the main thread nor SceneKit waits.
  func prepare(_ covers: [Cover]) async {
    let missing = Array(Set(covers).subtracting(textures.keys))
    let queue = queue
    await withTaskGroup(of: [(Cover, MTLTexture?)].self) { group in
      for first in 0..<8 {
        group.addTask {
          stride(from: first, to: missing.count, by: 8).map { i in
            autoreleasepool { (missing[i], Self.texture(missing[i].levels(), queue)) }
          }
        }
      }
      for await made in group where !Task.isCancelled {
        for (cover, texture) in made {
          textures[cover] = texture
        }
      }
    }
  }

  /// A cover and all its smaller copies (mipmaps). The GPU makes the ones that do not come with it.
  ///
  /// MTKTextureLoader forgets that a picture drawn in memory is in sRGB, so its colors would be wrong.
  private nonisolated static func texture(_ levels: [CGImage], _ queue: MTLCommandQueue) -> MTLTexture? {
    let full = levels[0]
    let shape = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .rgba8Unorm_srgb, width: full.width,
                                                         height: full.height, mipmapped: true)
    guard let texture = queue.device.makeTexture(descriptor: shape) else { return nil }
    for (level, image) in levels.enumerated() {
      let (width, height) = (image.width, image.height)
      let context = CGContext(data: nil, width: width, height: height, bitsPerComponent: 8,
                              bytesPerRow: width * 4, space: CGColorSpace(name: CGColorSpace.sRGB)!,
                              bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!
      context.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
      texture.replace(region: MTLRegionMake2D(0, 0, width, height), mipmapLevel: level,
                      withBytes: context.data!, bytesPerRow: width * 4)
    }
    if levels.count < texture.mipmapLevelCount {
      guard let commands = queue.makeCommandBuffer(), let copies = commands.makeBlitCommandEncoder() else {
        return nil
      }
      copies.generateMipmaps(for: texture)
      copies.endEncoding()
      commands.commit()
      commands.waitUntilCompleted()
    }
    return texture
  }

  /// Puts the boxes of the model on the shelf, at once. Their covers are ready.
  func show(_ model: ShelfModel, covers: [Cover]) {
    boxes.forEach { $0.removeFromParentNode() }
    boxes = model.games.indices.map { i in
      let mesh = meshes[model.games[i].box]!
      let geometry = SCNGeometry(sources: mesh.sources, elements: mesh.elements)
      let material = SCNMaterial()
      material.diffuse.contents = textures[covers[i]]
      material.diffuse.mipFilter = .linear  // without it, SceneKit never reads the smaller copies
      material.specular.contents = NSColor.white
      material.shininess = lighting.shininess
      geometry.materials = [material]
      let box = SCNNode(geometry: geometry)
      box.position = SCNVector3(model.places[i], 0, i == model.out ? ShelfModel.outDistance : 0)
      scene.rootNode.addChildNode(box)
      return box
    }
    target.position = model.out.map { boxes[$0].position } ?? SCNVector3Zero
    textures = textures.filter { covers.contains($0.key) }
  }

  func look(from place: Camera) {
    camera.position = SCNVector3(sin(place.angle) * place.distance, 0, cos(place.angle) * place.distance)
  }

  /// A point of the view, in its own coordinates.
  func box(under point: CGPoint) -> Int? {
    let hits = view.hitTest(point, options: [.searchMode: SCNHitTestSearchMode.closest.rawValue])
    return hits.first.flatMap { boxes.firstIndex(of: $0.node) }
  }

  /// The box comes forward, and what the camera looks at goes with it.
  func takeOut(_ box: Int, done: @escaping @MainActor () -> Void) {
    let out = SCNVector3(boxes[box].position.x, 0, ShelfModel.outDistance)
    move(boxes[box], to: out)
    move(target, to: out, done: done)
  }

  func putBack(_ box: Int, done: @escaping @MainActor () -> Void) {
    move(boxes[box], to: SCNVector3(boxes[box].position.x, 0, 0))
    move(target, to: SCNVector3Zero, done: done)
  }

  private func move(_ node: SCNNode, to place: SCNVector3, done: @escaping @MainActor () -> Void = {}) {
    let action = SCNAction.move(to: place, duration: ShelfModel.moveDuration)
    action.timingMode = .easeInEaseOut
    node.runAction(action) {
      DispatchQueue.main.async(execute: done)
    }
  }

  private func light() {
    frontSpot.light!.intensity = lighting.frontSpot
    topSpot.position.y = lighting.topSpotHeight
    topSpot.light!.attenuationEndDistance = lighting.topSpotReach
    topSpot.light!.spotOuterAngle = lighting.topSpotAngle
    boxes.forEach { $0.geometry!.firstMaterial!.shininess = lighting.shininess }
    floor.reflectivity = lighting.reflectivity
    floor.reflectionFalloffStart = lighting.reflectionStart
    floor.reflectionFalloffEnd = lighting.reflectionEnd
  }
}
