import Foundation
import UIKit

/// Flagstick photos and log thumbnails live only in the app's private Documents/photos folder.
enum PhotoStore {
    static var photosDir: URL {
        let base = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        let dir = base.appendingPathComponent("photos", isDirectory: true)
        if !FileManager.default.fileExists(atPath: dir.path) {
            try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        }
        return dir
    }

    /// Renders the image upright (orientation .up) so pixel coordinates match what is on screen.
    static func normalized(_ image: UIImage) -> UIImage {
        if image.imageOrientation == .up { return image }
        let format = UIGraphicsImageRendererFormat.default()
        format.scale = image.scale
        return UIGraphicsImageRenderer(size: image.size, format: format).image { _ in
            image.draw(in: CGRect(origin: .zero, size: image.size))
        }
    }

    /// Pixel dimensions of the upright image.
    static func pixelSize(_ image: UIImage) -> CGSize {
        if let cg = image.cgImage { return CGSize(width: cg.width, height: cg.height) }
        return CGSize(width: image.size.width * image.scale, height: image.size.height * image.scale)
    }

    static func scale(_ image: UIImage, maxSide: CGFloat) -> UIImage {
        let w = image.size.width
        let h = image.size.height
        let m = max(w, h)
        if m <= 0 || m <= maxSide { return image }
        let s = maxSide / m
        let size = CGSize(width: max(1, (w * s).rounded()), height: max(1, (h * s).rounded()))
        let format = UIGraphicsImageRendererFormat.default()
        format.scale = 1
        return UIGraphicsImageRenderer(size: size, format: format).image { _ in
            image.draw(in: CGRect(origin: .zero, size: size))
        }
    }

    /// Normalizes, downscales to 1600 px and stores the photo as JPEG; returns its file name.
    static func save(_ image: UIImage, id: String, maxSide: CGFloat = 1600) -> String? {
        let upright = normalized(image)
        let scaled = scale(upright, maxSide: maxSide)
        guard let data = scaled.jpegData(compressionQuality: 0.88) else { return nil }
        let name = "\(id).jpg"
        let url = photosDir.appendingPathComponent(name)
        do {
            try data.write(to: url, options: .atomic)
            return name
        } catch {
            return nil
        }
    }

    static func delete(_ name: String?) {
        guard let name = name else { return }
        try? FileManager.default.removeItem(at: photosDir.appendingPathComponent(name))
    }

    static func load(_ name: String?) -> UIImage? {
        guard let name = name else { return nil }
        guard let img = UIImage(contentsOfFile: photosDir.appendingPathComponent(name).path) else { return nil }
        return img
    }

    /// Small thumbnail for the log list (decoded at most `maxPixel` on the longer side).
    static func thumbnail(_ name: String?, maxPixel: CGFloat) -> UIImage? {
        guard let img = load(name) else { return nil }
        let size = pixelSize(img)
        let m = max(size.width, size.height)
        if m <= maxPixel { return img }
        let s = maxPixel / m
        let target = CGSize(width: max(1, (size.width * s).rounded()), height: max(1, (size.height * s).rounded()))
        let format = UIGraphicsImageRendererFormat.default()
        format.scale = 1
        return UIGraphicsImageRenderer(size: target, format: format).image { _ in
            img.draw(in: CGRect(origin: .zero, size: target))
        }
    }
}
