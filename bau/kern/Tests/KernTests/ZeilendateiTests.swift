import Foundation
import XCTest
@testable import Kern

/// Startprotokoll und Loops Durchgaenge: Dateien, an die nur angehaengt wird (T10, T13, T25).
final class ZeilendateiTests: XCTestCase {

    func testAnhaengenUndLesen() {
        let platte = MerkPlatte()
        let datei = Zeilendatei(platte: platte, name: "start.txt")
        XCTAssertEqual(datei.zeilen(), [])
        XCTAssertNil(datei.haengeAn([]))
        XCTAssertNil(platte.dateien["start.txt"], "nichts zu sagen, keine Datei")
        XCTAssertNil(datei.haengeAn(["eins", "zwei"]))
        XCTAssertNil(datei.haengeAn(["drei"]))
        XCTAssertEqual(datei.zeilen(), ["eins", "zwei", "drei"])
        XCTAssertEqual(platte.dateien["start.txt"], Data("eins\nzwei\ndrei\n".utf8))
        XCTAssertNil(datei.haengeAn([]))
        XCTAssertEqual(platte.dateien["start.txt"], Data("eins\nzwei\ndrei\n".utf8))
    }

    func testNachEinerHalbenZeileBeginntEineNeue() {
        let platte = MerkPlatte(["start.txt": Data("eins\nzw".utf8)])
        let datei = Zeilendatei(platte: platte, name: "start.txt")
        XCTAssertNil(datei.haengeAn(["zwei"]))
        XCTAssertEqual(platte.dateien["start.txt"], Data("eins\nzw\nzwei\n".utf8))
        XCTAssertEqual(datei.zeilen(), ["eins", "zw", "zwei"])
    }

    func testEinZeilenumbruchImTextTrenntNicht() {
        let platte = MerkPlatte()
        let datei = Zeilendatei(platte: platte, name: "start.txt")
        XCTAssertNil(datei.haengeAn(["a\nb\r\nc"]))
        XCTAssertEqual(datei.zeilen(), ["a b c"])
    }

    func testUnlesbareZeichenWerdenFragezeichen() {
        let platte = MerkPlatte(["start.txt": Data([0x61, 0xFF, 0x62, 0x0A, 0x63, 0x0A])])
        let datei = Zeilendatei(platte: platte, name: "start.txt")
        XCTAssertEqual(datei.zeilen(), ["a?b", "c"])
    }

    func testGesperrtWirdNichtAngefasst() {
        let platte = MerkPlatte(["start.txt": Data("eins\n".utf8)])
        platte.gesperrt = ["start.txt"]
        let datei = Zeilendatei(platte: platte, name: "start.txt")
        XCTAssertEqual(datei.haengeAn(["zwei"]), Plattenfehler(art: .gesperrt, nummer: 1))
        XCTAssertNil(datei.zeilen())
        XCTAssertEqual(platte.schreibende, 0)
    }

    func testAbsturzAnJederStelle() {
        for stoerung in MerkPlatte.Stoerung.allCases where stoerung != .halbOhneMeldung {
            for schritt in 1...2 {
                let platte = MerkPlatte(["start.txt": Data("eins\n".utf8)])
                platte.stoere(bei: schritt, mit: stoerung)
                let fehler = Zeilendatei(platte: platte, name: "start.txt").haengeAn(["zweite Zeile"])
                XCTAssertNotNil(fehler)
                platte.neustart()
                let danach = Zeilendatei(platte: platte, name: "start.txt")
                XCTAssertNil(danach.haengeAn(["zweite Zeile"]))
                let zeilen = danach.zeilen() ?? []
                XCTAssertEqual(zeilen.first, "eins")
                XCTAssertEqual(zeilen.last, "zweite Zeile", "\(stoerung) \(schritt)")
                XCTAssertLessThanOrEqual(zeilen.count, 3)
            }
        }
    }
}
