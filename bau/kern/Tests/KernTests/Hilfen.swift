import Foundation
import XCTest
@testable import Kern

/// Fester Zufall: Dieselbe Startzahl gibt immer dieselbe Folge. So laesst sich jeder rote Lauf wiederholen.
struct Wuerfel: RandomNumberGenerator {
    private var zustand: UInt64

    init(_ startzahl: UInt64) {
        zustand = startzahl
    }

    mutating func next() -> UInt64 {
        zustand &+= 0x9E37_79B9_7F4A_7C15
        var wert = zustand
        wert = (wert ^ (wert >> 30)) &* 0xBF58_476D_1CE4_E5B9
        wert = (wert ^ (wert >> 27)) &* 0x94D0_49BB_1331_11EB
        return wert ^ (wert >> 31)
    }

    mutating func zahl(_ bereich: ClosedRange<Int>) -> Int {
        Int.random(in: bereich, using: &self)
    }

    mutating func trifft(einsVon anzahl: Int) -> Bool {
        zahl(1...anzahl) == 1
    }
}

/// Mit KERN_KURZ=1 laufen die Zufallstests kuerzer. Das braucht nur absichtlich.py.
enum Laenge {
    static let kurz = ProcessInfo.processInfo.environment["KERN_KURZ"] == "1"

    static func anzahl(_ voll: Int, kurz wenige: Int) -> Int {
        kurz ? wenige : voll
    }
}

func testzone(_ name: String, file: StaticString = #filePath, line: UInt = #line) throws -> TimeZone {
    try XCTUnwrap(TimeZone(identifier: name), "Zeitzone \(name) fehlt", file: file, line: line)
}

/// Ein Moment in Weltzeit, unabhaengig vom Kern gerechnet: mit Apples Kalender.
func moment(
    _ jahr: Int, _ monat: Int, _ tag: Int, _ stunde: Int, _ minute: Int, _ sekunde: Int = 0,
    tausendstel: Int = 0
) throws -> Date {
    var kalender = Calendar(identifier: .gregorian)
    kalender.timeZone = try XCTUnwrap(TimeZone(secondsFromGMT: 0))
    let teile = DateComponents(year: jahr, month: monat, day: tag, hour: stunde, minute: minute, second: sekunde)
    let voll = try XCTUnwrap(kalender.date(from: teile))
    return voll.addingTimeInterval(Double(tausendstel) / 1000)
}

func zeit(_ text: String, file: StaticString = #filePath, line: UInt = #line) throws -> Zeitpunkt {
    try XCTUnwrap(Zeitpunkt(text: text), "nicht lesbar: \(text)", file: file, line: line)
}
