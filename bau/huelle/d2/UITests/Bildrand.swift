import CoreGraphics
import UIKit
import XCTest

/// Der linke Rand eines Fotos, je Punkt eine Farbe. Fuer `Marke`.
@MainActor
enum Bildrand {
    static func lies(_ foto: XCUIScreenshot) -> [Marke.Farbe] {
        let bild = foto.image
        let hoehe = Int(bild.size.height)
        guard let inhalt = bild.cgImage, hoehe > 0, let flaeche = CGContext(
            data: nil, width: 4, height: hoehe, bitsPerComponent: 8, bytesPerRow: 16, space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
        else {
            return []
        }
        flaeche.interpolationQuality = .none
        flaeche.draw(inhalt, in: CGRect(x: 0, y: 0, width: bild.size.width, height: CGFloat(hoehe)))
        guard let punkte = flaeche.data?.assumingMemoryBound(to: UInt8.self) else {
            return []
        }
        // Der zweite Punkt von links. Ganz am Rand mischt sich vielleicht etwas hinein.
        return (0..<hoehe).map { (punkte[$0 * 16 + 4], punkte[$0 * 16 + 5], punkte[$0 * 16 + 6]) }
    }
}
