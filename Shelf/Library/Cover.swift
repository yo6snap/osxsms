// SPDX-FileCopyrightText: 2026 Olivier Parra
// SPDX-FileContributor: Claude (Anthropic)
// SPDX-License-Identifier: MIT

import AppKit
import PDFKit
import UniformTypeIdentifiers

/// The paper insert of a box, laid flat: back, spine, front, with the dark margin of the plastic around it.
/// It is the picture of the player, or a neutral one that the app draws (ADR 0011).
struct Cover: Hashable {
  var title: String
  var author: String?
  var year: Int?
  var box: Box
  var picture: URL?
  var modified: Date?  // of the picture: when it changes, this is another cover
  var height: Int      // in pixels

  /// Without a picture that can be read, the app draws the cover.
  init(of game: Game, picture file: URL?, height: Int) {
    title = game.title
    author = game.author
    year = game.year
    box = game.box
    self.height = height
    if let file, let source = CGImageSourceCreateWithURL(file as CFURL, nil),
       CGImageSourceGetCount(source) > 0 {
      picture = file
      let values = try? file.resourceValues(forKeys: [.contentModificationDateKey])
      modified = values?.contentModificationDate
    }
  }

  /// All the covers of a shelf take 1 GB at most. Up to 28 of them are 2,048 pixels high, and more games have
  /// smaller ones.
  static func height(for count: Int) -> Int {
    let shape = (2 * Box.width + Box.fat.thickness) / Box.height
    let pixel = 4.0 * 4 / 3  // bytes, with the smaller copies
    return min(2048, Int((1e9 / pixel / shape / Double(max(count, 1))).squareRoot()))
  }

  /// The cover at its full size. When the app draws it, its smaller copies come too: each one is half as wide
  /// and half as high as the one before, down to a single pixel. From afar, a box shows one of them.
  func levels() -> [CGImage] {
    if let image = picture.flatMap(framed) {
      return [image]
    }
    // Both sides can be halved many times, so that the lines of the grid stay on whole pixels.
    let high = max(1, height / 256) * 256
    let wide = Int(Double(high) * (2 * Box.width + box.thickness) / Box.height) / 64 * 64
    return (0...Int(log2(Double(wide)))).map { drawn(width: max(1, wide >> $0), height: max(1, high >> $0)) }
  }

  // MARK: The picture of the player

  /// The margin is 0.75 % of the width of the paper on each side, about 2 mm. A small picture stays small.
  private func framed(_ picture: URL) -> CGImage? {
    let widest = Int(Double(height) * (2 * Box.width + box.thickness) / Box.height / 1.015)
    let options: [CFString: Any] = [
      kCGImageSourceCreateThumbnailFromImageAlways: true,
      kCGImageSourceCreateThumbnailWithTransform: true,
      kCGImageSourceThumbnailMaxPixelSize: widest,
    ]
    guard let source = CGImageSourceCreateWithURL(picture as CFURL, nil),
          let paper = CGImageSourceGetType(source) as String? == UTType.pdf.identifier
            ? Self.page(of: picture, widest: widest)
            : CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary) else {
      return nil
    }
    let margin = paper.width * 15 / 1000
    let context = Self.plastic(width: paper.width + margin, height: paper.height + margin)
    // An odd pixel goes to the right and to the bottom.
    let place = CGPoint(x: margin / 2, y: (margin + 1) / 2)
    context.draw(paper, in: CGRect(origin: place, size: CGSize(width: paper.width, height: paper.height)))
    return context.makeImage()
  }

  /// The first page of a PDF: it has a size on paper, and none in pixels. When its file says where the
  /// printer cuts, what is outside stays out.
  private static func page(of file: URL, widest: Int) -> CGImage? {
    guard let document = PDFDocument(url: file), let page = document.page(at: 0) else { return nil }
    return withExtendedLifetime(document) {
      page.thumbnail(of: CGSize(width: widest, height: widest), for: .trimBox)
        .cgImage(forProposedRect: nil, context: nil, hints: nil)
    }
  }

  /// A dark rectangle, to draw on.
  private static func plastic(width: Int, height: Int) -> CGContext {
    let context = CGContext(data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
                            space: CGColorSpace(name: CGColorSpace.sRGB)!,
                            bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!
    context.setFillColor(gray(0.15))
    context.fill(CGRect(x: 0, y: 0, width: width, height: height))
    return context
  }

  private static func gray(_ level: CGFloat) -> CGColor {
    CGColor(srgbRed: level, green: level, blue: level, alpha: 1)
  }

  // MARK: The one that the app draws

  /// White paper with a fine gray grid, and the title in black. The size is in pixels, all the rest is in
  /// millimeters.
  private func drawn(width: Int, height: Int) -> CGImage {
    let side = Box.width * 1000, spine = box.thickness * 1000, high = Box.height * 1000
    let whole = 2 * side + spine
    let margin = whole * 0.0075 / 1.015
    let paper = CGRect(x: margin, y: margin, width: whole - 2 * margin, height: high - 2 * margin)

    let context = Self.plastic(width: width, height: height)
    let scale = CGAffineTransform(scaleX: Double(width) / whole, y: Double(height) / high)
    context.clip(to: paper.applying(scale))
    context.setFillColor(Self.gray(1))
    context.fill(paper.applying(scale))
    Self.drawGrid(in: context)

    // A letter has the same place in every copy, instead of the nearest pixel.
    context.concatenate(scale)
    context.setAllowsFontSmoothing(false)
    context.setShouldSubpixelPositionFonts(true)
    context.setShouldSubpixelQuantizeFonts(false)

    // The front, then the back.
    let left = whole / 2 + spine / 2 + 10
    let back = margin + 10
    let room = side - 20 - margin
    var lines: [(Line, CGPoint)] = []
    for line in Line.wrap(title, size: 17, room: room, most: 4) {
      lines.append((line, CGPoint(x: left, y: high - 34 - Double(lines.count) * line.size * 1.12)))
    }
    let made = [author, year.map(String.init)].compactMap { $0 }.joined(separator: "  ·  ")
    if !made.isEmpty {
      let line = Line.fit(made, size: 5.6, weight: .medium, gray: 0.32, room: room)
      lines += [(line, CGPoint(x: left, y: 14)), (line, CGPoint(x: back, y: 14))]
    }
    lines.append((Line.fit(title, size: 7.5, room: room), CGPoint(x: back, y: 24)))
    Self.write(lines, in: context)

    // The spine reads from top to bottom.
    context.translateBy(x: whole / 2, y: high / 2)
    context.rotate(by: -.pi / 2)
    let line = Line.fit(title, size: spine / 2, room: high - 40)
    Self.write([(line, CGPoint(x: -line.width / 2, y: (line.descent - line.ascent) / 2))], in: context)
    return context.makeImage()!
  }

  /// Sixteen squares in the height, in pixels. The middle of the spine is in the middle of a square.
  ///
  /// From afar, a line should be thinner than a pixel. It keeps a whole one and becomes lighter instead, but
  /// more slowly than it should, so that the eye still sees the grid.
  private static func drawGrid(in context: CGContext) {
    let (width, height) = (Double(context.width), Double(context.height))
    let step = height / 16, line = step / 32
    context.setFillColor(gray(1 - 0.22 * min(1, line).squareRoot()))
    for i in -20...20 {
      let x = (width / 2 + (Double(i) + 0.5) * step).rounded(.down)
      let y = (height / 2 + Double(i) * step).rounded(.down)
      context.fill(CGRect(x: x, y: 0, width: max(1, line), height: height))
      context.fill(CGRect(x: 0, y: y, width: width, height: max(1, line)))
    }
  }

  /// The white under every line comes first, so that it never cuts the letters of the line above.
  private static func write(_ lines: [(Line, CGPoint)], in context: CGContext) {
    context.setFillColor(gray(1))
    for (line, place) in lines {
      let letters = CGRect(x: place.x, y: place.y - line.descent,
                           width: line.width, height: line.ascent + line.descent)
      context.fill(letters.insetBy(dx: -2, dy: -0.6))
    }
    for (line, place) in lines {
      context.textPosition = place
      CTLineDraw(line.text, context)
    }
  }

  /// A line of text, and its measures.
  private struct Line {
    let text: CTLine
    let size, width, ascent, descent: Double

    init(_ string: String, size: Double, weight: NSFont.Weight = .bold, gray: CGFloat = 0.1) {
      text = CTLineCreateWithAttributedString(NSAttributedString(string: string, attributes: [
        .font: NSFont.systemFont(ofSize: size, weight: weight),
        .foregroundColor: NSColor(srgbRed: gray, green: gray, blue: gray, alpha: 1),
      ]))
      var ascent: CGFloat = 0, descent: CGFloat = 0
      width = CTLineGetTypographicBounds(text, &ascent, &descent, nil)
      self.size = size
      self.ascent = ascent
      self.descent = descent
    }

    /// The largest letters that fit in the room.
    static func fit(_ string: String, size: Double, weight: NSFont.Weight = .bold, gray: CGFloat = 0.1,
                    room: Double) -> Line {
      let line = Line(string, size: size, weight: weight, gray: gray)
      let fits = line.width <= room
      return fits ? line : fit(string, size: size * 0.96, weight: weight, gray: gray, room: room)
    }

    /// A few lines, cut between the words. The letters shrink until everything fits.
    static func wrap(_ string: String, size: Double, room: Double, most: Int) -> [Line] {
      var rows: [String] = []
      for word in string.split(whereSeparator: \.isWhitespace) {
        if let last = rows.last, Line("\(last) \(word)", size: size).width <= room {
          rows[rows.count - 1] = "\(last) \(word)"
        } else {
          rows.append(String(word))
        }
      }
      let lines = rows.map { Line($0, size: size) }
      let fits = lines.count <= most && lines.allSatisfy { $0.width <= room }
      return fits ? lines : wrap(string, size: size * 0.96, room: room, most: most)
    }
  }
}
