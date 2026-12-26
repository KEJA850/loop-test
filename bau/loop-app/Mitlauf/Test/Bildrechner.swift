import ImageIO
import UIKit

/// Macht aus dem gewaehlten Foto das, was hinter den vier Reitern liegt.
enum Bildrechner {
    /// Neu gerechnet, in der richtigen Lage und ohne Ort und Datum, die im Original stehen. `nil`: kein Bild.
    static func verkleinert(_ daten: Data) -> Data? {
        let wunsch: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: Fotoablage.laengsteSeite,
        ]
        guard let quelle = CGImageSourceCreateWithData(daten as CFData, nil),
              let bild = CGImageSourceCreateThumbnailAtIndex(quelle, 0, wunsch as CFDictionary) else {
            return nil
        }
        return UIImage(cgImage: bild).jpegData(compressionQuality: 0.8)
    }
}
