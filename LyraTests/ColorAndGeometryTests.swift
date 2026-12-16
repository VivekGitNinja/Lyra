import AppKit
import XCTest
@testable import Lyra

final class ColorAndGeometryTests: XCTestCase {

    private func solidImage(red: CGFloat, green: CGFloat, blue: CGFloat) -> NSImage {
        let size = NSSize(width: 64, height: 64)
        let image = NSImage(size: size)
        image.lockFocus()
        NSColor(calibratedRed: red, green: green, blue: blue, alpha: 1).setFill()
        NSRect(origin: .zero, size: size).fill()
        image.unlockFocus()
        return image
    }

    func testDominantColorOfSolidImage() {
        let image = solidImage(red: 0.85, green: 0.2, blue: 0.25)
        let colors = DominantColorExtractor.dominantColors(from: image, count: 2)
        XCTAssertFalse(colors.isEmpty)
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        (colors[0].usingColorSpace(.sRGB) ?? colors[0]).getRed(&r, green: &g, blue: &b, alpha: &a)
        // Exact components shift through calibrated->device RGB conversion
        // in the resize step, so assert the colour's identity instead:
        // strongly red-dominant, close to the painted colour.
        XCTAssertEqual(r, 0.85, accuracy: 0.15)
        XCTAssertGreaterThan(r, g + 0.3)
        XCTAssertGreaterThan(r, b + 0.3)
        XCTAssertLessThan(g, 0.45)
        XCTAssertLessThan(b, 0.5)
    }

    func testDominantColorDarkImageStillReturnsTint() {
        // Near-black artwork: the brightness filter would drop every pixel,
        // the fallback pass must still return a colour.
        let image = solidImage(red: 0.03, green: 0.03, blue: 0.06)
        let colors = DominantColorExtractor.dominantColors(from: image, count: 2)
        XCTAssertFalse(colors.isEmpty)
    }

    func testPerimeterPointStaysOnFrame() {
        let rect = CGRect(x: 10, y: 10, width: 400, height: 300)
        let length = lyraPerimeterLength(rect: rect, cornerRadius: 28)
        XCTAssertGreaterThan(length, 0)
        for step in stride(from: 0.0, to: 1.0, by: 0.05) {
            let p = lyraPerimeterPoint(rect: rect, cornerRadius: 28, distance: CGFloat(step) * length)
            XCTAssertGreaterThanOrEqual(p.x, rect.minX - 0.5)
            XCTAssertLessThanOrEqual(p.x, rect.maxX + 0.5)
            XCTAssertGreaterThanOrEqual(p.y, rect.minY - 0.5)
            XCTAssertLessThanOrEqual(p.y, rect.maxY + 0.5)
        }
        // Start of the top edge.
        let start = lyraPerimeterPoint(rect: rect, cornerRadius: 28, distance: 0)
        XCTAssertEqual(start.y, rect.minY, accuracy: 0.5)
    }
}
