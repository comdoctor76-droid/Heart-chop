import AppKit
import CoreText

/// CoreGraphics 로 그리는 판. 높이 900 짜리 가상 좌표(위가 0)를 실제 화면(아래가 0)에 맞춘다.
final class MacCanvas: Canvas {
    private struct FontKey: Hashable {
        let size: Double, bold: Bool
    }

    private final class Face {
        let font: CTFont
        var glyphs: [Character: CGGlyph] = [:]

        init(_ key: FontKey) {
            font = CTFontCreateWithName((key.bold ? "Menlo-Bold" : "Menlo-Regular") as CFString, CGFloat(key.size), nil)
        }

        /// 글꼴에 없는 글자는 0.
        func glyph(_ c: Character) -> CGGlyph {
            if let known = glyphs[c] { return known }
            let units = Array(String(c).utf16)
            var found = [CGGlyph](repeating: 0, count: units.count)
            let ok = CTFontGetGlyphsForCharacters(font, units, &found, units.count)
            let glyph = ok ? found[0] : 0
            glyphs[c] = glyph
            return glyph
        }
    }

    private(set) var width = 1440.0
    var opacity = 1.0 { didSet { context?.setAlpha(CGFloat(opacity)) } }

    private var context: CGContext?
    private var faces: [FontKey: Face] = [:]
    private var stills: [String: CGImage] = [:]
    private var stillSize = CGSize.zero
    private let space = CGColorSpace(name: CGColorSpace.sRGB)!

    /// size 크기의 화면에 장면 하나를 그린다.
    func render(in target: CGContext, size: CGSize, _ body: (Canvas) -> Void) {
        guard size.width > 0, size.height > 0 else { return }
        let scale = Double(size.height) / height
        width = Double(size.width) / scale
        let device = target.convertToDeviceSpace(size)
        let pixels = CGSize(width: abs(device.width).rounded(), height: abs(device.height).rounded())
        if pixels != stillSize {
            stillSize = pixels
            stills.removeAll()
        }
        target.saveGState()
        target.scaleBy(x: CGFloat(scale), y: CGFloat(scale))
        target.textMatrix = .identity
        context = target
        opacity = 1
        body(self)
        context = nil
        target.restoreGState()
    }

    /// 화면을 바꿀 때 이전 화면의 그림을 비운다.
    func forgetStills() { stills.removeAll() }

    private func color(_ ink: Ink) -> CGColor {
        CGColor(colorSpace: space, components: [CGFloat(ink.hex >> 16 & 255) / 255, CGFloat(ink.hex >> 8 & 255) / 255,
                                                CGFloat(ink.hex & 255) / 255, CGFloat(ink.alpha)])!
    }

    private func box(_ x: Double, _ y: Double, _ w: Double, _ h: Double) -> CGRect {
        CGRect(x: x, y: height - y - h, width: w, height: h)
    }

    private func trace(_ points: [Point]) {
        guard let first = points.first else { return }
        context?.beginPath()
        context?.move(to: CGPoint(x: first.x, y: height - first.y))
        for p in points.dropFirst() { context?.addLine(to: CGPoint(x: p.x, y: height - p.y)) }
    }

    func rect(_ x: Double, _ y: Double, _ w: Double, _ h: Double, _ ink: Ink) {
        context?.setFillColor(color(ink))
        context?.fill(box(x, y, w, h))
    }

    func frame(_ x: Double, _ y: Double, _ w: Double, _ h: Double, _ ink: Ink, _ line: Double) {
        context?.setStrokeColor(color(ink))
        context?.stroke(box(x, y, w, h), width: CGFloat(line))
    }

    func poly(_ points: [Point], _ ink: Ink) {
        trace(points)
        context?.closePath()
        context?.setFillColor(color(ink))
        context?.fillPath()
    }

    func path(_ points: [Point], _ ink: Ink, _ line: Double, dash: [Double]) {
        trace(points)
        context?.setStrokeColor(color(ink))
        context?.setLineWidth(CGFloat(line))
        context?.setLineDash(phase: 0, lengths: dash.map { CGFloat($0) })
        context?.strokePath()
    }

    func glyphs(_ list: [Glyph], size: Double, _ ink: Ink, bold: Bool) {
        guard let context = context, !list.isEmpty else { return }
        let key = FontKey(size: size, bold: bold)
        let face: Face
        if let known = faces[key] { face = known } else {
            face = Face(key)
            faces[key] = face
        }
        let fill = color(ink)
        context.setFillColor(fill)
        var ids: [CGGlyph] = [], places: [CGPoint] = []
        ids.reserveCapacity(list.count)
        places.reserveCapacity(list.count)
        for g in list {
            let place = CGPoint(x: g.x, y: height - g.y), id = face.glyph(g.character)
            if id != 0 {
                ids.append(id)
                places.append(place)
            } else {
                // Menlo 에 없는 기호는 시스템이 고른 다른 글꼴로 그린다.
                let text = NSAttributedString(string: String(g.character), attributes: [
                    NSAttributedString.Key(kCTFontAttributeName as String): face.font,
                    NSAttributedString.Key(kCTForegroundColorAttributeName as String): fill,
                ])
                context.textPosition = place
                CTLineDraw(CTLineCreateWithAttributedString(text), context)
                // CTLineDraw 가 남긴 글자 위치를 지운다. 남으면 이후의 글자가 모두 그만큼 밀린다.
                context.textMatrix = .identity
                context.setFillColor(fill)
            }
        }
        if !ids.isEmpty { CTFontDrawGlyphs(face.font, ids, places, ids.count, context) }
    }

    private func gradient(_ stops: [Stop]) -> CGGradient? {
        CGGradient(colorsSpace: space, colors: stops.map { color($0.ink) } as CFArray, locations: stops.map { CGFloat($0.at) })
    }

    func vertical(_ x: Double, _ y: Double, _ w: Double, _ h: Double, _ stops: [Stop]) {
        guard let context = context, let gradient = gradient(stops) else { return }
        context.saveGState()
        context.clip(to: box(x, y, w, h))
        context.drawLinearGradient(gradient, start: CGPoint(x: 0, y: height - y), end: CGPoint(x: 0, y: height - y - h), options: [])
        context.restoreGState()
    }

    func radial(_ x: Double, _ y: Double, _ rx: Double, _ ry: Double, _ stops: [Stop]) {
        guard let context = context, let gradient = gradient(stops), rx > 0 else { return }
        context.saveGState()
        context.translateBy(x: CGFloat(x), y: CGFloat(height - y))
        context.scaleBy(x: 1, y: CGFloat(ry / rx))
        // 끝 색이 투명하지 않으면 바깥까지 이어서 칠한다.
        let options: CGGradientDrawingOptions = (stops.last?.ink.alpha ?? 0) > 0 ? .drawsAfterEndLocation : []
        context.drawRadialGradient(gradient, startCenter: .zero, startRadius: 0, endCenter: .zero, endRadius: CGFloat(rx), options: options)
        context.restoreGState()
    }

    func clip(_ x: Double, _ y: Double, _ w: Double, _ h: Double, _ body: () -> Void) {
        guard w > 0, h > 0 else { return }
        context?.saveGState()
        context?.clip(to: box(x, y, w, h))
        body()
        context?.restoreGState()
    }

    func still(_ key: String, _ body: () -> Void) {
        guard let target = context else { return }
        if stills[key] == nil, let bitmap = CGContext(data: nil, width: max(1, Int(stillSize.width)), height: max(1, Int(stillSize.height)),
                                                      bitsPerComponent: 8, bytesPerRow: 0, space: space,
                                                      bitmapInfo: CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue) {
            bitmap.scaleBy(x: stillSize.width / CGFloat(width), y: stillSize.height / CGFloat(height))
            context = bitmap
            body()
            context = target
            stills[key] = bitmap.makeImage()
        }
        guard let image = stills[key] else { return body() }
        target.saveGState()
        target.interpolationQuality = .none
        target.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
        target.restoreGState()
    }
}
