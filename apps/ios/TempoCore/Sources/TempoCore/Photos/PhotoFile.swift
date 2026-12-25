import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers

public enum PhotoFile {
    /// The upright photo as a JPEG at most `width` wide, without its place, time or camera details. Never scales up.
    public static func shrink(_ data: Data, width: Int, quality: Double) -> Data? {
        guard width > 0,
              let source = CGImageSourceCreateWithData(data as CFData, nil),
              let about = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any],
              let across = about[kCGImagePropertyPixelWidth] as? Double,
              let down = about[kCGImagePropertyPixelHeight] as? Double,
              across > 0, down > 0 else {
            return nil
        }
        // Orientations 5 to 8 are quarter turns, so the stored sides are swapped.
        let tiff = about[kCGImagePropertyTIFFDictionary] as? [CFString: Any]
        let orientation = about[kCGImagePropertyOrientation] as? Int ?? tiff?[kCGImagePropertyTIFFOrientation] as? Int ?? 1
        let turned = (5...8).contains(orientation)
        let scale = min(1, Double(width) / (turned ? down : across))
        guard let image = thumbnail(source, longest: max(across, down) * scale) else {
            return nil
        }
        let out = NSMutableData()
        guard let writer = CGImageDestinationCreateWithData(out, UTType.jpeg.identifier as CFString, 1, nil) else {
            return nil
        }
        CGImageDestinationAddImage(writer, image, [kCGImageDestinationLossyCompressionQuality: quality] as CFDictionary)
        return CGImageDestinationFinalize(writer) ? out as Data : nil
    }

    /// A file decoded at about the size it is shown.
    public static func image(at url: URL, longest: Double) -> CGImage? {
        guard longest.isFinite, let source = CGImageSourceCreateWithURL(url as CFURL, nil) else {
            return nil
        }
        return thumbnail(source, longest: longest)
    }

    /// When the camera says it was taken: DateTimeOriginal with OffsetTimeOriginal when there is one, else read in `zone`. Nil when missing or unreadable.
    public static func takenAt(_ data: Data, zone: TimeZone) -> Date? {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil),
              let about = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any],
              let exif = about[kCGImagePropertyExifDictionary] as? [CFString: Any],
              let text = exif[kCGImagePropertyExifDateTimeOriginal] as? String,
              let stamp = parseDateTime(text) else {
            return nil
        }
        if let rawOffset = exif[kCGImagePropertyExifOffsetTimeOriginal] {
            guard let offsetText = rawOffset as? String else {
                return nil
            }
            if !isBlankOffset(offsetText) {
                guard let offset = parseOffset(offsetText) else {
                    return nil
                }
                let seconds = stamp.day.number * 86_400 + stamp.hour * 3600 + stamp.minute * 60 + stamp.second - offset
                return Date(timeIntervalSince1970: Double(seconds))
            }
        }
        let (year, month, day) = stamp.day.ymd
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = zone
        return calendar.date(from: DateComponents(
            year: year, month: month, day: day,
            hour: stamp.hour, minute: stamp.minute, second: stamp.second
        ))
    }

    private static func thumbnail(_ source: CGImageSource, longest: Double) -> CGImage? {
        CGImageSourceCreateThumbnailAtIndex(source, 0, [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceShouldCacheImmediately: true,
            kCGImageSourceThumbnailMaxPixelSize: max(1, longest.rounded()),
        ] as CFDictionary)
    }

    private static func parseDateTime(_ text: String) -> (day: LocalDay, hour: Int, minute: Int, second: Int)? {
        let bytes = Array(text.utf8)
        guard bytes.count == 19,
              bytes[4] == 0x3A, bytes[7] == 0x3A,
              bytes[10] == 0x20,
              bytes[13] == 0x3A, bytes[16] == 0x3A,
              let year = digits(bytes[0..<4]), year >= 1,
              let month = digits(bytes[5..<7]), (1...12).contains(month),
              let dayOfMonth = digits(bytes[8..<10]), (1...31).contains(dayOfMonth),
              let hour = digits(bytes[11..<13]), (0...23).contains(hour),
              let minute = digits(bytes[14..<16]), (0...59).contains(minute),
              let second = digits(bytes[17..<19]), (0...59).contains(second) else {
            return nil
        }
        let day = LocalDay(year: year, month: month, day: dayOfMonth)
        guard day.ymd == (year, month, dayOfMonth) else {
            return nil
        }
        return (day, hour, minute, second)
    }

    /// Cameras that do not know the zone write spaces or an empty tag instead of omitting it.
    private static func isBlankOffset(_ text: String) -> Bool {
        text.utf8.allSatisfy({ $0 == 0x20 }) || text == "   :  " || text == "+  :  " || text == "-  :  "
    }

    private static func parseOffset(_ text: String) -> Int? {
        if text == "Z" || text == "z" {
            return 0
        }
        let bytes = Array(text.utf8)
        guard let first = bytes.first, first == 0x2B || first == 0x2D else {
            return nil
        }
        let sign = first == 0x2B ? 1 : -1
        let hours: Int?
        let minutes: Int?
        if bytes.count == 6, bytes[3] == 0x3A {
            hours = digits(bytes[1..<3])
            minutes = digits(bytes[4..<6])
        } else if bytes.count == 5 {
            hours = digits(bytes[1..<3])
            minutes = digits(bytes[3..<5])
        } else {
            return nil
        }
        guard let hours, let minutes,
              (0...18).contains(hours), (0...59).contains(minutes),
              hours * 3600 + minutes * 60 <= 18 * 3600 else {
            return nil
        }
        return sign * (hours * 3600 + minutes * 60)
    }

    private static func digits(_ bytes: ArraySlice<UInt8>) -> Int? {
        var value = 0
        for byte in bytes {
            guard (0x30...0x39).contains(byte) else {
                return nil
            }
            value = value * 10 + Int(byte - 0x30)
        }
        return value
    }
}
