import CoreGraphics
import Foundation
import ImageIO
import Testing
import UniformTypeIdentifiers
@testable import TempoCore

@Suite("Photo files")
struct PhotoFileTests {
    /// Builds a test JPEG in memory with optional EXIF, GPS or orientation tags.
    static func makeJPEG(
        width: Int,
        height: Int,
        orientation: Int = 1,
        redBox: CGRect? = nil,
        greenBox: CGRect? = nil,
        properties extra: [CFString: Any] = [:]
    ) throws -> Data {
        let space = CGColorSpaceCreateDeviceRGB()
        let context = try #require(CGContext(
            data: nil,
            width: width,
            height: height,
            bitsPerComponent: 8,
            bytesPerRow: 0,
            space: space,
            bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue
        ))
        context.setFillColor(red: 0.1, green: 0.1, blue: 0.15, alpha: 1)
        context.fill(CGRect(x: 0, y: 0, width: width, height: height))
        if let redBox {
            context.setFillColor(red: 1, green: 0, blue: 0, alpha: 1)
            context.fill(redBox)
        }
        if let greenBox {
            context.setFillColor(red: 0, green: 1, blue: 0, alpha: 1)
            context.fill(greenBox)
        }
        let cgImage = try #require(context.makeImage())
        let out = NSMutableData()
        let writer = try #require(CGImageDestinationCreateWithData(out, UTType.jpeg.identifier as CFString, 1, nil))
        var props: [CFString: Any] = [
            kCGImageDestinationLossyCompressionQuality: 0.95,
            kCGImagePropertyOrientation: orientation,
        ]
        for (key, value) in extra {
            props[key] = value
        }
        CGImageDestinationAddImage(writer, cgImage, props as CFDictionary)
        #expect(CGImageDestinationFinalize(writer))
        return out as Data
    }

    /// Reads the raw stored raster without applying any orientation tag, so uprightness is tested on the pixels themselves.
    private static func rawImage(_ data: Data) throws -> CGImage {
        let source = try #require(CGImageSourceCreateWithData(data as CFData, nil))
        return try #require(CGImageSourceCreateImageAtIndex(source, 0, nil))
    }

    private static func properties(_ data: Data) throws -> [CFString: Any] {
        let source = try #require(CGImageSourceCreateWithData(data as CFData, nil))
        return try #require(CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any])
    }

    private static func pixel(_ image: CGImage, x: Int, yFromTop: Int) throws -> (r: UInt8, g: UInt8, b: UInt8) {
        var bytes = [UInt8](repeating: 0, count: 4)
        let space = CGColorSpaceCreateDeviceRGB()
        let context = try #require(CGContext(
            data: &bytes,
            width: 1,
            height: 1,
            bitsPerComponent: 8,
            bytesPerRow: 4,
            space: space,
            bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue
        ))
        context.draw(image, in: CGRect(
            x: -x,
            y: -(image.height - 1 - yFromTop),
            width: image.width,
            height: image.height
        ))
        return (bytes[0], bytes[1], bytes[2])
    }

    @Test("A wide or tall picture shrinks down to at most the target width")
    func shrinkBig() throws {
        let landscape = try Self.makeJPEG(width: 2400, height: 1600)
        let shrunkLandscape = try #require(PhotoFile.shrink(landscape, width: 768, quality: 0.6))
        let landImage = try Self.rawImage(shrunkLandscape)
        #expect(landImage.width == 768)
        #expect(landImage.height == 512)

        let portrait = try Self.makeJPEG(width: 1800, height: 2400)
        let shrunkPortrait = try #require(PhotoFile.shrink(portrait, width: 1280, quality: 0.8))
        let portImage = try Self.rawImage(shrunkPortrait)
        #expect(portImage.width == 1280)
        #expect(portImage.height == 1707)
    }

    @Test("A small picture is never scaled up")
    func smallStaysSmall() throws {
        let small = try Self.makeJPEG(width: 420, height: 300)
        let shrunk = try #require(PhotoFile.shrink(small, width: 1280, quality: 0.8))
        let image = try Self.rawImage(shrunk)
        #expect(image.width == 420)
        #expect(image.height == 300)
    }

    /// Upright scene is 600x400 with red at top-left and green at bottom-right.
    /// Shrinking to width 450 tests that quarter turns (stored 400x600) measure width along the upright 600 side, not the stored 400 side.
    @Test("Orientations 1, 3, 6 and 8 are stored upright with their upright width", arguments: [1, 3, 6, 8])
    func orientations(_ orientation: Int) throws {
        let box = 120
        let raw: Data
        switch orientation {
        case 1:
            raw = try Self.makeJPEG(
                width: 600, height: 400, orientation: 1,
                redBox: CGRect(x: 0, y: 400 - box, width: box, height: box),
                greenBox: CGRect(x: 600 - box, y: 0, width: box, height: box)
            )
        case 3:
            raw = try Self.makeJPEG(
                width: 600, height: 400, orientation: 3,
                redBox: CGRect(x: 600 - box, y: 0, width: box, height: box),
                greenBox: CGRect(x: 0, y: 400 - box, width: box, height: box)
            )
        case 6:
            raw = try Self.makeJPEG(
                width: 400, height: 600, orientation: 6,
                redBox: CGRect(x: 0, y: 0, width: box, height: box),
                greenBox: CGRect(x: 400 - box, y: 600 - box, width: box, height: box)
            )
        default:
            raw = try Self.makeJPEG(
                width: 400, height: 600, orientation: 8,
                redBox: CGRect(x: 400 - box, y: 600 - box, width: box, height: box),
                greenBox: CGRect(x: 0, y: 0, width: box, height: box)
            )
        }

        let shrunk = try #require(PhotoFile.shrink(raw, width: 450, quality: 0.85))
        let props = try Self.properties(shrunk)
        #expect((props[kCGImagePropertyOrientation] as? Int ?? 1) == 1)

        let image = try Self.rawImage(shrunk)
        #expect(image.width == 450)
        #expect(image.height == 300)

        let topLeft = try Self.pixel(image, x: 20, yFromTop: 20)
        let topRight = try Self.pixel(image, x: 430, yFromTop: 20)
        let bottomLeft = try Self.pixel(image, x: 20, yFromTop: 280)
        let bottomRight = try Self.pixel(image, x: 430, yFromTop: 280)

        #expect(topLeft.r > 200 && topLeft.g < 60 && topLeft.b < 60)
        #expect(bottomRight.g > 200 && bottomRight.r < 60 && bottomRight.b < 60)
        #expect(topRight.r < 80 && topRight.g < 80)
        #expect(bottomLeft.r < 80 && bottomLeft.g < 80)
    }

    @Test("Shrinking strips GPS, EXIF date, camera and maker details")
    func stripsMetadata() throws {
        let rich = try Self.makeJPEG(width: 1600, height: 1200, properties: [
            kCGImagePropertyGPSDictionary: [
                kCGImagePropertyGPSLatitude: 37.8136,
                kCGImagePropertyGPSLatitudeRef: "S",
                kCGImagePropertyGPSLongitude: 144.9631,
                kCGImagePropertyGPSLongitudeRef: "E",
            ],
            kCGImagePropertyExifDictionary: [
                kCGImagePropertyExifDateTimeOriginal: "2026:12:25 08:15:30",
                kCGImagePropertyExifDateTimeDigitized: "2026:12:25 08:15:30",
                kCGImagePropertyExifOffsetTimeOriginal: "+11:00",
                kCGImagePropertyExifLensMake: "Apple",
                kCGImagePropertyExifLensModel: "Back Camera",
            ],
            kCGImagePropertyTIFFDictionary: [
                kCGImagePropertyTIFFMake: "Apple",
                kCGImagePropertyTIFFModel: "iPhone",
                kCGImagePropertyTIFFSoftware: "26.0",
                kCGImagePropertyTIFFDateTime: "2026:12:25 08:15:30",
            ],
            kCGImagePropertyMakerAppleDictionary: [
                "1": "maker-note",
            ],
        ])

        let before = try Self.properties(rich)
        #expect(before[kCGImagePropertyGPSDictionary] != nil)
        #expect(before[kCGImagePropertyTIFFDictionary] != nil)

        let shrunk = try #require(PhotoFile.shrink(rich, width: 768, quality: 0.8))
        let props = try Self.properties(shrunk)
        #expect(props[kCGImagePropertyGPSDictionary] == nil)
        #expect(props[kCGImagePropertyTIFFDictionary] == nil)
        #expect(props[kCGImagePropertyMakerAppleDictionary] == nil)

        let exif = props[kCGImagePropertyExifDictionary] as? [CFString: Any]
        #expect(exif?[kCGImagePropertyExifDateTimeOriginal] == nil)
        #expect(exif?[kCGImagePropertyExifDateTimeDigitized] == nil)
        #expect(exif?[kCGImagePropertyExifOffsetTimeOriginal] == nil)
        #expect(exif?[kCGImagePropertyExifLensMake] == nil)
        #expect(exif?[kCGImagePropertyExifLensModel] == nil)
        #expect(PhotoFile.takenAt(shrunk, zone: .gmt) == nil)
    }

    @Test("takenAt uses OffsetTimeOriginal when present, falls back to zone, and rejects bad dates")
    func takenAt() throws {
        let melbourne = try #require(TimeZone(identifier: "Australia/Melbourne"))
        let newYork = try #require(TimeZone(identifier: "America/New_York"))

        let withOffset = try Self.makeJPEG(width: 80, height: 80, properties: [
            kCGImagePropertyExifDictionary: [
                kCGImagePropertyExifDateTimeOriginal: "2026:12:25 08:15:30",
                kCGImagePropertyExifOffsetTimeOriginal: "+11:00",
            ],
        ])
        // 2026-12-25 08:15:30 +11:00 is 2026-12-24 21:15:30 UTC, whatever fallback zone is passed.
        let expectedUTC = Date(timeIntervalSince1970: Double(LocalDay(year: 2026, month: 12, day: 24).number * 86_400 + 21 * 3600 + 15 * 60 + 30))
        #expect(PhotoFile.takenAt(withOffset, zone: newYork) == expectedUTC)

        let withoutOffset = try Self.makeJPEG(width: 80, height: 80, properties: [
            kCGImagePropertyExifDictionary: [
                kCGImagePropertyExifDateTimeOriginal: "2026:12:25 08:15:30",
            ],
        ])
        #expect(PhotoFile.takenAt(withoutOffset, zone: melbourne) == expectedUTC)
        let expectedNY = Date(timeIntervalSince1970: Double(LocalDay(year: 2026, month: 12, day: 25).number * 86_400 + 13 * 3600 + 15 * 60 + 30))
        #expect(PhotoFile.takenAt(withoutOffset, zone: newYork) == expectedNY)

        let blankOffset = try Self.makeJPEG(width: 80, height: 80, properties: [
            kCGImagePropertyExifDictionary: [
                kCGImagePropertyExifDateTimeOriginal: "2026:12:25 08:15:30",
                kCGImagePropertyExifOffsetTimeOriginal: "   :  ",
            ],
        ])
        #expect(PhotoFile.takenAt(blankOffset, zone: melbourne) == expectedUTC)

        let noDate = try Self.makeJPEG(width: 80, height: 80)
        #expect(PhotoFile.takenAt(noDate, zone: melbourne) == nil)

        for badDate in ["not-a-date", "0000:00:00 00:00:00", "2026:02:29 08:15:30", "2026:12:25 24:00:00"] {
            let bad = try Self.makeJPEG(width: 80, height: 80, properties: [
                kCGImagePropertyExifDictionary: [
                    kCGImagePropertyExifDateTimeOriginal: badDate,
                ],
            ])
            #expect(PhotoFile.takenAt(bad, zone: melbourne) == nil)
        }

        let badOffset = try Self.makeJPEG(width: 80, height: 80, properties: [
            kCGImagePropertyExifDictionary: [
                kCGImagePropertyExifDateTimeOriginal: "2026:12:25 08:15:30",
                kCGImagePropertyExifOffsetTimeOriginal: "+99:00",
            ],
        ])
        #expect(PhotoFile.takenAt(badOffset, zone: melbourne) == nil)
    }

    @Test("Decoding from disk scales to about the shown size")
    func imageAtURL() throws {
        let folder = FileManager.default.temporaryDirectory.appending(path: "photo-file-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }

        let url = folder.appending(path: "sample.jpg")
        try Self.makeJPEG(width: 1200, height: 800).write(to: url)

        let decoded = try #require(PhotoFile.image(at: url, longest: 300))
        #expect(decoded.width == 300)
        #expect(decoded.height == 200)
        #expect(PhotoFile.image(at: folder.appending(path: "missing.jpg"), longest: 300) == nil)
        #expect(PhotoFile.image(at: url, longest: .nan) == nil)
    }

    @Test("Garbage data returns nil without crashing")
    func garbage() throws {
        let samples = [
            Data(),
            Data("not an image at all".utf8),
            Data([0xFF, 0xD8, 0xFF, 0xE0, 0x00]),
        ]
        for sample in samples {
            #expect(PhotoFile.shrink(sample, width: 768, quality: 0.8) == nil)
            #expect(PhotoFile.takenAt(sample, zone: .gmt) == nil)
        }
        let valid = try Self.makeJPEG(width: 100, height: 100)
        #expect(PhotoFile.shrink(valid, width: 0, quality: 0.8) == nil)
        #expect(PhotoFile.shrink(valid, width: -10, quality: 0.8) == nil)
    }
}
