import Foundation
import ImageIO

/// Auto FOV for uploaded photos from EXIF (CGImageSource):
///  - FocalLenIn35mmFilm (preferred) → long-axis FOV via the 4:3 35mm-equivalent formula
///  - FocalLength (physical mm) → long-axis FOV against the typical 7.0 mm phone sensor long side
enum ExifFov {
    private static func exif(_ data: Data) -> [CFString: Any]? {
        guard let src = CGImageSourceCreateWithData(data as CFData, nil) else { return nil }
        guard let props = CGImageSourceCopyPropertiesAtIndex(src, 0, nil) as? [CFString: Any] else { return nil }
        return props[kCGImagePropertyExifDictionary] as? [CFString: Any]
    }

    private static func number(_ value: Any?) -> Double? {
        if let d = value as? Double { return d }
        if let n = value as? NSNumber { return n.doubleValue }
        return nil
    }

    /// 35mm-equivalent focal length, if the photo carries it.
    static func focal35(data: Data) -> Double? {
        guard let e = exif(data) else { return nil }
        if let f = number(e[kCGImagePropertyExifFocalLenIn35mmFilm]), f > 0 { return f }
        return nil
    }

    /// Long-axis FOV in degrees, or nil when the file carries no focal data.
    static func longVfovDeg(data: Data) -> Double? {
        guard let e = exif(data) else { return nil }
        if let f35 = number(e[kCGImagePropertyExifFocalLenIn35mmFilm]), f35 > 0 {
            return Logic.vfovFromFocal35(f35)
        }
        if let fl = number(e[kCGImagePropertyExifFocalLength]), fl > 0 {
            return Logic.vfovFromFocal(sensorAxisMm: Logic.defaultSensorLongMm, focalMm: fl)
        }
        return nil
    }
}
