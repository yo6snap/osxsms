// SPDX-FileCopyrightText: 2026 Olivier Parra
// SPDX-FileContributor: Claude (Anthropic)
// SPDX-License-Identifier: MIT

import CoreGraphics
import Foundation
import ImageIO
import Testing
import UniformTypeIdentifiers

/// The pictures are made here, in a folder of their own.
final class CoverTests {
  private let folder = URL.temporaryDirectory.appending(path: UUID().uuidString)

  init() throws {
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
  }

  deinit {
    try? FileManager.default.removeItem(at: folder)
  }

  /// A picture of one color, on the disk.
  private func write(_ name: String, _ width: Int, _ height: Int, orientation: Int = 1) {
    let context = CGContext(data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
                            space: CGColorSpace(name: CGColorSpace.sRGB)!,
                            bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!
    context.setFillColor(CGColor(srgbRed: 200 / 255, green: 100 / 255, blue: 50 / 255, alpha: 1))
    context.fill(CGRect(x: 0, y: 0, width: width, height: height))
    let file = folder.appending(path: name) as CFURL
    let target = CGImageDestinationCreateWithURL(file, UTType.png.identifier as CFString, 1, nil)!
    let options = [kCGImagePropertyOrientation: orientation] as CFDictionary
    CGImageDestinationAddImage(target, context.makeImage()!, options)
    CGImageDestinationFinalize(target)
  }

  /// A sheet for the printer: a cover of one color, and another color around it, where the paper is cut.
  private func writeSheet(_ name: String) {
    var sheet = CGRect(x: 0, y: 0, width: 842, height: 595)
    var cover = CGRect(x: 41, y: 56, width: 760, height: 482)
    let context = CGContext(folder.appending(path: name) as CFURL, mediaBox: &sheet, nil)!
    let trim = Data(bytes: &cover, count: MemoryLayout<CGRect>.size)
    context.beginPDFPage([kCGPDFContextTrimBox: trim] as CFDictionary)
    context.setFillColor(CGColor(srgbRed: 0, green: 0, blue: 1, alpha: 1))
    context.fill(sheet)
    context.setFillColor(CGColor(srgbRed: 200 / 255, green: 100 / 255, blue: 50 / 255, alpha: 1))
    context.fill(cover)
    context.endPDFPage()
    context.closePDF()
  }

  private func cover(_ title: String = "Example", _ picture: String? = nil, box: Box = .fat,
                     height: Int = 2048) -> Cover {
    Cover(of: Game(file: "Example.zip", title: title, box: box),
          picture: picture.map { folder.appending(path: $0) }, height: height)
  }

  /// The red, green and blue of a picture, row after row from the top.
  private func pixels(_ image: CGImage) -> (_ x: Int, _ y: Int) -> [UInt8] {
    let context = CGContext(data: nil, width: image.width, height: image.height, bitsPerComponent: 8,
                            bytesPerRow: image.width * 4, space: CGColorSpace(name: CGColorSpace.sRGB)!,
                            bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!
    context.draw(image, in: CGRect(x: 0, y: 0, width: image.width, height: image.height))
    let bytes = [UInt8](Data(bytes: context.data!, count: image.width * image.height * 4))
    return { x, y in Array(bytes[(y * image.width + x) * 4 ..< (y * image.width + x) * 4 + 3]) }
  }

  @Test("The margin goes around the picture of the player, and does not touch it")
  func margin() {
    write("Example.png", 1000, 620)
    let image = cover("Example", "Example.png").levels()[0]
    #expect(image.width == 1015 && image.height == 635)
    let pixel = pixels(image)
    for (x, y) in [(0, 0), (6, 300), (1007, 300), (500, 6), (500, 627), (1014, 634)] {
      #expect(pixel(x, y) == [38, 38, 38], "\(x), \(y)")
    }
    for (x, y) in [(7, 7), (500, 300), (1006, 626)] {
      #expect(pixel(x, y) == [200, 100, 50], "\(x), \(y)")
    }
  }

  @Test("A large picture gets smaller, and one that lies on its side stands up")
  func size() {
    write("Large.png", 5596, 3476)
    let large = cover("Example", "Large.png").levels()[0]
    #expect((2040...2048).contains(large.height) && (3260...3268).contains(large.width))
    write("Side.png", 620, 1000, orientation: 6)
    let side = cover("Example", "Side.png").levels()[0]
    #expect(side.width == 1015 && side.height == 635)
  }

  @Test("A PDF is as sharp as the shelf gets, and the printer's sheet around the cover stays out")
  func pdf() throws {
    writeSheet("Example.pdf")
    let image = cover("Example", "Example.pdf").levels()[0]
    try #require((3260...3268).contains(image.width) && (2085...2095).contains(image.height))
    let pixel = pixels(image)
    for (x, y) in [(0, 0), (image.width - 1, image.height - 1)] {
      #expect(pixel(x, y) == [38, 38, 38], "\(x), \(y)")
    }
    for (x, y) in [(30, 30), (1600, 1000), (image.width - 31, image.height - 31)] {
      #expect(pixel(x, y) == [200, 100, 50], "\(x), \(y)")
    }
  }

  @Test("Without a picture that can be read, the app draws the cover")
  func drawnInstead() throws {
    try Data("not a picture".utf8).write(to: folder.appending(path: "Text.png"))
    for name in [nil, "Nowhere.png", "Text.png", ""] {
      let cover = cover("Example", name)
      #expect(cover.picture == nil)
      #expect(cover.levels()[0].height == 2048)
    }
  }

  @Test("A picture that changed is another cover")
  func modified() throws {
    write("Example.png", 100, 62)
    let first = cover("Example", "Example.png")
    #expect(first == cover("Example", "Example.png"))
    let file = folder.appending(path: "Example.png").path
    let past = Date(timeIntervalSince1970: 0)
    try FileManager.default.setAttributes([.modificationDate: past], ofItemAtPath: file)
    #expect(first != cover("Example", "Example.png"))
  }

  @Test("The drawn cover has the shape of its box, and a margin of 2 mm", arguments: [Box.fat, .slim])
  func drawn(box: Box) {
    let image = cover(box: box).levels()[0]
    let millimeter = 2048 / 178.0
    #expect(image.height == 2048)
    let width = (2 * 129 + box.thickness * 1000) * millimeter
    #expect((width - 64 ... width).contains(Double(image.width)))
    let pixel = pixels(image)
    #expect(pixel(0, 0) == [38, 38, 38])
    #expect(pixel(Int(1.9 * millimeter), 1024) == [38, 38, 38])
    #expect(pixel(Int(2.3 * millimeter), Int(3 * millimeter)) == [255, 255, 255])
  }

  @Test("A title never leaves the paper, and always leaves a cover", arguments: [
    "", "A", "Example", "Supercalifragilisticexpialidocious", "Yōkai Burū 北斗の拳 🎮",
    Array(repeating: "Example", count: 60).joined(separator: " "),
  ])
  func titles(title: String) {
    let image = cover(title, box: .slim).levels()[0]
    let pixel = pixels(image)
    // The last 8 mm of the front, and the first ones of the back, only have paper and lines.
    for x in [2.5, 6, 263.5, 268] {
      for y in stride(from: 3, to: 175, by: 0.5) {
        let (column, row) = (x * Double(image.width) / 271, y * Double(image.height) / 178)
        #expect(pixel(Int(column), Int(row))[0] > 150, "\(x), \(y)")
      }
    }
  }

  @Test("The drawn cover brings all its smaller copies, and a picture brings none")
  func levels() {
    let levels = cover().levels()
    #expect(levels.count == 12)
    for (level, image) in levels.enumerated() {
      #expect(image.width == max(1, levels[0].width >> level) && image.height == max(1, 2048 >> level))
    }
    write("Example.png", 1000, 620)
    #expect(cover("Example", "Example.png").levels().count == 1)
  }

  /// The copies go down to the size of a box at the far end of the shelf, in the smallest window.
  @Test("From afar, the lines of the grid keep their place, on whole pixels, and fade slowly", arguments: [
    (height: 2048, first: 0, grays: [199, 199, 199, 215, 227, 235]),
    (height: 1399, first: 2, grays: [211, 224, 233, 239]),
  ])
  func grid(height: Int, first: Int, grays: [UInt8]) {
    let levels = cover(height: height).levels()
    for (level, gray) in zip(first..., grays) {
      let image = levels[level], pixel = pixels(image)
      let step = Double(image.height) / 16
      let row = Int(Double(image.height) / 2 - step / 2)
      let back = image.width / 40 ..< image.width * 2 / 5  // it has no letters at this height
      let lines = (-20 ... -1).flatMap { i in
        let x = Int(Double(image.width) / 2 + (Double(i) + 0.5) * step)
        return x ..< x + max(1, Int(step / 32))
      }
      for x in back {
        #expect(pixel(x, row)[0] == (lines.contains(x) ? gray : 255), "copy \(level), column \(x)")
      }
    }
  }

  @Test("The letters of a smaller copy are where they were")
  func letters() {
    let levels = cover().levels()
    let (full, quarter) = (pixels(levels[0]), pixels(levels[2]))
    var most = 0
    for y in 50..<125 {
      for x in 475..<690 {  // around the title, on the front
        let square = (0..<16).map { Int(full(4 * x + $0 % 4, 4 * y + $0 / 4)[0]) }
        most = max(most, abs(square.reduce(0, +) / 16 - Int(quarter(x, y)[0])))
      }
    }
    #expect((1..<100).contains(most))
  }

  @Test("The covers of a shelf take 1 GB at most")
  func memory() {
    #expect(Cover.height(for: 0) == 2048 && Cover.height(for: 28) == 2048)
    #expect((1395...1400).contains(Cover.height(for: 60)))
    for count in [1, 28, 29, 60, 300] {
      let levels = cover(height: Cover.height(for: count)).levels()
      let bytes = levels.reduce(0) { $0 + $1.width * $1.height * 4 }
      #expect(count * bytes <= 1_000_000_000)
    }
    #expect(cover(height: Cover.height(for: 5000)).levels()[0].height == 256)
  }
}
