import AppKit

/// Extracts the dominant colours of an image (used to tint the constellation
/// halo with the current track's album colours).
enum DominantColorExtractor {

    /// Returns up to `count` dominant colours, most frequent first.
    /// Near-black and near-white pixels are ignored (they make poor tints).
    static func dominantColors(from image: NSImage, count: Int = 2) -> [NSColor] {
        guard let cgImage = image.cgImage(forProposedRect: nil, context: nil, hints: nil) else { return [] }
        let size = 48
        guard let resized = resize(cgImage: cgImage, to: CGSize(width: size, height: size)),
              let data = resized.dataProvider?.data,
              let bytes = CFDataGetBytePtr(data) else { return [] }

        let bytesPerPixel = 4
        let bytesPerRow = resized.bytesPerRow
        // Bucket key -> (count, r, g, b). Buckets quantize to 32 levels.
        var buckets: [Int: (count: Int, r: Int, g: Int, b: Int)] = [:]
        for y in 0 ..< size {
            for x in 0 ..< size {
                let offset = y * bytesPerRow + x * bytesPerPixel
                let r = Int(bytes[offset])
                let g = Int(bytes[offset + 1])
                let b = Int(bytes[offset + 2])
                let a = Int(bytes[offset + 3])
                guard a > 32 else { continue }
                let brightness = (r + g + b) / 3
                guard brightness > 24 && brightness < 250 else { continue }
                let key = ((r / 32) << 10) | ((g / 32) << 5) | (b / 32)
                if var bucket = buckets[key] {
                    bucket.count += 1
                    buckets[key] = bucket
                } else {
                    buckets[key] = (1, r, g, b)
                }
            }
        }

        let sorted = buckets.values.sorted { $0.count > $1.count }
        var result: [NSColor] = []
        for bucket in sorted {
            let color = NSColor(
                calibratedRed: CGFloat(bucket.r) / 255,
                green: CGFloat(bucket.g) / 255,
                blue: CGFloat(bucket.b) / 255,
                alpha: 1
            )
            // Skip colours too close to one already picked.
            let tooClose = result.contains { existing in
                var er: CGFloat = 0, eg: CGFloat = 0, eb: CGFloat = 0, ea: CGFloat = 0
                existing.getRed(&er, green: &eg, blue: &eb, alpha: &ea)
                let dr = er - CGFloat(bucket.r) / 255
                let dg = eg - CGFloat(bucket.g) / 255
                let db = eb - CGFloat(bucket.b) / 255
                return (dr * dr + dg * dg + db * db) < 0.02
            }
            if !tooClose { result.append(color) }
            if result.count >= count { break }
        }
        return result
    }

    private static func resize(cgImage: CGImage, to size: CGSize) -> CGImage? {
        let colorSpace = CGColorSpaceCreateDeviceRGB()
        guard let context = CGContext(
            data: nil,
            width: Int(size.width),
            height: Int(size.height),
            bitsPerComponent: 8,
            bytesPerRow: 0,
            space: colorSpace,
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else { return nil }
        context.interpolationQuality = .low
        context.draw(cgImage, in: CGRect(origin: .zero, size: size))
        return context.makeImage()
    }
}
