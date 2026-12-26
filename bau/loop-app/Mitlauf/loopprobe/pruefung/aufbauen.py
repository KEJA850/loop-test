"""Stellt in Ubuntu einen Ordner zusammen, in dem Loops eigener Rechenteil mit unseren Dateien uebersetzt und laeuft.
Aufruf: aufbauen.py <build-src> <bau/loop/rechnung> <bau/kern> <Zielordner>

Echt und unveraendert sind: LoopKit (Rechnung und alle Speicher), LoopCore, LoopDataManager.swift mit unserem Patch und der Kern.
Nachgemacht sind nur Apples Bausteine (ersatz/). Im kopierten Text wird nur getauscht, was Linux nicht kennt, siehe tausche()."""
import re, shutil, subprocess, sys
from pathlib import Path

QUELLE, HIER, KERN, ZIEL = (Path(a).resolve() for a in sys.argv[1:5])
ERSATZ = HIER / "pruefung/ersatz"
S = ZIEL / "Sources"


def lies(p): return p.read_bytes().decode("utf-8").replace("\r\n", "\n")


def schreibe(p, t):
    p.parent.mkdir(parents=True, exist_ok=True)
    if not p.exists() or p.read_text(encoding="utf-8") != t:      # sonst uebersetzt Swift jedes Mal alles neu
        p.write_text(t, encoding="utf-8")


def tausche(t):
    t = re.sub(r"^import (os\.(log|lock)|OSLog)$", "import os", t, flags=re.M)
    t = re.sub(r"\bNS(CompoundPredicate|Predicate|SortDescriptor)\b", r"KD\1", t)
    t = re.sub(r"^import (UserNotifications|WatchKit|Security|AudioToolbox|AVFoundation)\n", "", t, flags=re.M)
    t = re.sub(r"\b(MeasurementFormatter|DateComponentsFormatter)\b", r"KD\1", t)
    t = t.replace("@nonobjc ", "")
    return t


STANDARD = {"Bool": "false", "Double": "0", "Int64": "0", "Int16": "0", "Int32": "0", "String": '""', "Date": ".distantPast", "NSNumber": "0", "Data": "Data()"}


def objekt(klasse, eigenschaften):
    """Core-Data-Klasse: aus `@NSManaged` werden gewoehnliche Felder, der Rest bleibt Loops Code."""
    felder = []
    for m in re.finditer(r"@NSManaged (?:public )?var (\w+): ([\w\[\]]+\??)", eigenschaften):
        art = m[2]
        felder.append(f"    public var {m[1]}: {art} = {'nil' if art.endswith('?') else STANDARD[art]}")
    zaehler = [n for n in ("anchorKey", "modificationCounter") if re.search(rf"var {n}: Int64", eigenschaften)]
    felder.append("    override func setPrimitiveValue(_ v: Any?, forKey k: String) {\n" + "".join(
        f'        if k == "{n}" {{ {n} = v as! Int64 }}\n' for n in zaehler) + "    }")
    klasse = re.sub(r"(class \w+: NSManagedObject \{\n)", lambda m: m[1] + "\n".join(felder) + "\n", klasse, count=1)
    return klasse, re.sub(r"^\s*@NSManaged .*\n", "", eigenschaften, flags=re.M)


def ohne_managed(t):
    """Steht `@NSManaged` in der Klasse selbst, wird es dort ein gewoehnliches Feld."""
    def feld(m): return f"{m[1]}var {m[2]}: {m[3]} = {'nil' if m[3][-1] in '?!' else STANDARD[m[3]]}"
    return re.sub(r"@NSManaged ((?:public |internal )?)var (\w+): ([\w\[\]]+[?!]?)", feld, t)


def loopkit():
    q, z = QUELLE / "LoopKit/LoopKit", S / "LoopKit"
    weg = {"UnfairLock.swift", "HealthKitSampleStore.swift", "HealthStoreUnitCache.swift", "KeychainManager.swift", "NSManagedObjectContext.swift", "PersistenceController.swift",
           "ModelMappingv4v5Tov6Policy.swift", "Modelv3EntityMigrationPolicy.swift", "HKHealthStore.swift", "AlertSoundPlayer.swift", "NSUserActivity+CarbKit.swift"}
    weg |= set((HIER / "pruefung/ohne-loopkit.txt").read_text(encoding="utf-8").split())
    da = set()
    for p in sorted(q.rglob("*.swift")):
        rel = p.relative_to(q).as_posix()
        if p.name in weg or p.name.endswith("+CoreDataProperties.swift"): continue
        t = lies(p)
        e = p.with_name(p.stem.split("+")[0] + "+CoreDataProperties.swift")
        if e.exists() and (p.name.endswith("+CoreDataClass.swift") or "+" not in p.name):
            t, eig = objekt(t, lies(e))
            schreibe(z / e.relative_to(q), tausche(eig)); da.add(e.relative_to(q).as_posix())
        schreibe(z / rel, tausche(ohne_managed(t))); da.add(rel)
    return z, da


def loopcore():
    q, z, da = QUELLE / "Loop/LoopCore", S / "LoopCore", set()
    for n in ("LoopSettings.swift", "LoopCoreConstants.swift", "NSUserDefaults.swift", "PotentialCarbEntryUserInfo.swift", "Result.swift", "HKUnit.swift", "MissedMealNotification.swift", "IdentifiableClass.swift", "LiveActivitySettings.swift", "LocalizedString.swift", "PersistedProperty.swift"):
        schreibe(z / n, re.sub(r"(?<!\.)\bsetValue\(", "set(", tausche(lies(q / n)))); da.add(n)
    for n in ("NSTimeInterval.swift", "NSBundle.swift"):                          # gehoert in Loop zu mehreren Zielen
        schreibe(z / n, tausche(lies(QUELLE / "Loop/Common/Extensions" / n))); da.add(n)
    return z, da


def loop():
    z, da = S / "Loop", set()
    # Unsere drei Patches, genau so wie im Bau
    p = ZIEL / "gepatcht/Loop"
    shutil.rmtree(ZIEL / "gepatcht", ignore_errors=True)
    dateien = (HIER / "pruefung/loop-dateien.txt").read_text(encoding="utf-8").split("\n")
    dateien = [d for d in dateien if d and not d.startswith("#")]
    geaendert = set()
    for n in sorted((HIER / "patches").glob("*.patch")):
        geaendert |= set(re.findall(r"^diff --git a/Loop/(.+?) b/", lies(n), re.M))
    for d in sorted(set(dateien) | geaendert):
        schreibe(p / d, lies(QUELLE / "Loop" / d))
    for n in sorted((HIER / "patches").glob("*.patch")):
        subprocess.run(["git", "apply", str(n)], cwd=ZIEL / "gepatcht", check=True)
    for d in dateien:
        # In der App reicht ein `import` irgendwo im Ziel. Hier eine Zeile davor, dann stimmen die Zeilennummern bis auf eins.
        t = "import Combine; import UIKit; import CoreData\n" + tausche(lies(p / d))
        schreibe(z / Path(d).name, t); da.add(Path(d).name)
    # Die Tagesdateien schreibt und liest die Huelle. Hier ihre echte Datei, dann faellt ein anderer Name sofort auf.
    for d in [*sorted(HIER.glob("Mitlauf/Gemeinsam/*.swift")), *sorted(HIER.glob("Mitlauf/Test/*.swift")), HIER.parents[1] / "huelle/Mitlauf/Test/Tagesdateien.swift"]:
        schreibe(z / "Mitlauf" / d.name, lies(d)); da.add(f"Mitlauf/{d.name}")
    return z, da


def ersatz(name, z, da):
    for p in sorted((ERSATZ / name).glob("*.swift")):
        schreibe(z / f"Ersatz-{p.name}", lies(p)); da.add(f"Ersatz-{p.name}")


PAKET = '''// swift-tools-version: 5.9
import PackageDescription
let alt: [SwiftSetting] = [.define("TESTFASSUNG"), .unsafeFlags(["-suppress-warnings"])]
let package = Package(name: "Loopprobe", dependencies: [.package(path: "kern")], targets: [
    .target(name: "HealthKit", swiftSettings: alt), .target(name: "CoreData", swiftSettings: alt), .target(name: "Combine", swiftSettings: alt),
    .target(name: "UIKit", swiftSettings: alt), .target(name: "WidgetKit", swiftSettings: alt), .target(name: "os", swiftSettings: alt),
    .target(name: "LoopKit", dependencies: ["HealthKit", "CoreData", "os"], swiftSettings: alt),
    .target(name: "LoopCore", dependencies: ["LoopKit"], swiftSettings: alt),
    .target(name: "LoopKitUI", dependencies: ["LoopKit"], swiftSettings: alt), .target(name: "MockKit", dependencies: ["LoopKit"], swiftSettings: alt),
    .target(name: "MockKitUI", dependencies: ["MockKit"], swiftSettings: alt), .target(name: "UserNotifications", swiftSettings: alt),
    .target(name: "Loop", dependencies: ["LoopKit", "LoopCore", "LoopKitUI", "MockKit", "Combine", "UIKit", "WidgetKit", .product(name: "Kern", package: "kern")], swiftSettings: [.define("TESTFASSUNG")]),
    .testTarget(name: "LoopKitTests", dependencies: ["LoopKit"], swiftSettings: alt),
    .testTarget(name: "LoopTests", dependencies: ["Loop", "MockKitUI", "UserNotifications", .product(name: "Kern", package: "kern")], swiftSettings: [.define("TESTFASSUNG")]),
])
'''

for name, bau in (("LoopKit", loopkit), ("LoopCore", loopcore), ("Loop", loop)):
    z, da = bau()
    ersatz(name, z, da)
    for p in z.rglob("*.swift"):
        if p.relative_to(z).as_posix() not in da: p.unlink()
for n in ("HealthKit", "CoreData", "Combine", "UIKit", "WidgetKit", "os", "LoopKitUI", "MockKit", "MockKitUI", "UserNotifications"):
    for p in (ERSATZ / n).glob("*.swift"): schreibe(S / n / p.name, lies(p))
schreibe(ZIEL / "Package.swift", PAKET)
t, da = ZIEL / "Tests/LoopTests", set()
for o in (HIER / "Mitlauf/Tests/Test", HIER / "pruefung/tests"):
    for p in sorted(o.glob("*.swift")):
        text = lies(p)
        if p.name == "SperrenTests.swift":                       # hier nur uebersetzen, laufen erst am Mac
            for f in ("setUp", "tearDown"):
                text = text.replace(f"override func {f}() async throws {{\n", f"override func {f}() async throws {{\n        let istMac = false\n        guard istMac else {{ {'throw XCTSkip(' + chr(34) + 'nur am Mac' + chr(34) + ')' if f == 'setUp' else 'return'} }}\n", 1)
        schreibe(t / p.name, text); da.add(p.name)
for p in t.glob("*.swift"):
    if p.name not in da: p.unlink()
# Loops eigene Tests zur Rechnung. Sie zeigen, ob Apples nachgemachte Bausteine hier dasselbe tun wie die echten.
q, t, da = QUELLE / "LoopKit/LoopKitTests", ZIEL / "Tests/LoopKitTests", {"Vorlagen.swift"}
for n in ("InsulinMathTests.swift", "CarbMathTests.swift", "GlucoseMathTests.swift", "DoseMathTests.swift", "LoopMathTests.swift"):
    text = tausche(lies(q / n)).replace("-> Self {\n        let formatter = self.init()", "-> ISO8601DateFormatter {\n        let formatter = ISO8601DateFormatter()")
    schreibe(t / n, text); da.add(n)
gleich = re.search(r"extension BolusRecommendationNotice: *Equatable \{.*?\n\}\n", lies(q / "BolusRecommendationTests.swift"), re.S)[0]
schreibe(t / "Vorlagen.swift", "@testable import LoopKit\n" + gleich + """import XCTest
import Foundation
public typealias JSONDictionary = [String: Any]
extension XCTestCase {
    static let vorlagen: [String: String] = {
        var a: [String: String] = [:]
        for case let p as String in FileManager.default.enumerator(atPath: "%s")! where p.hasSuffix(".json") { a[String(p.split(separator: "/").last!.dropLast(5))] = "%s/" + p }
        return a
    }()
    public func loadFixture<T>(_ n: String) -> T { try! JSONSerialization.jsonObject(with: Data(contentsOf: URL(fileURLWithPath: Self.vorlagen[n]!)), options: []) as! T }
}
""" % ((ZIEL / "Vorlagen").as_posix(), (ZIEL / "Vorlagen").as_posix()))
subprocess.run(["rsync", "-a", "--delete", f"{q}/Fixtures/", f"{ZIEL}/Vorlagen/"], check=True)
subprocess.run(["rsync", "-a", "--delete", "--exclude", ".build", f"{KERN}/", f"{ZIEL}/kern/"], check=True)
print("aufgebaut:", {n: len(list((S / n).rglob('*.swift'))) for n in ("LoopKit", "LoopCore", "Loop")})
