"""Was die Skripte über die Seite (bau/seite) und den Kern (bau/kern) wissen müssen (T5, T6). Liest nur.
Gebraucht von projekt_vorbereiten.py, tor1.py und tor3.py, damit alle drei dieselbe Liste nehmen.
Welche Dateien die Seite in der App hat, sagt bau/seite/bauen.mjs. Hier steht darum keine Liste und keine Zahl."""
import re
from pathlib import Path

NUR_PC = "gespielt.js"
SCHALTDATEI = "Test/Webansicht.swift"      # gibt es sie, ist die Seite Pflicht (T5, T19)
APP = "bau/seite/app"
KERNPAKET = "bau/kern"


def seite_ist_pflicht(mitlauf):
    return (Path(mitlauf) / SCHALTDATEI).is_file()


def lies(pfad):
    """So wie bauen.mjs: ohne Windows-Zeilenenden, sonst wäre auf dem PC alles anders."""
    return Path(pfad).read_text(encoding="utf-8").replace("\r\n", "\n")


def liste_aus_bauen(text):
    """Die Namen aus `return { 'index.html': …, … }` in baueApp(). Liest das zu wenig, fällt es auf: Dann liegt in app mehr, als in der Liste steht."""
    m = re.search(r"function baueApp\([\s\S]*?\n\}", text)
    return re.findall(r"""^\s*['"]([^'"\n]+\.\w+)['"]\s*:""", m[0], re.M) if m else []


def seitendateien(mitlauf):
    """Gibt (Namen, Mängel). Verglichen wird in beide Richtungen: Fehlt etwas im Ordner, und liegt etwas darin, das nicht zur Seite gehört?"""
    bauen, app = Path(mitlauf) / "bau/seite/bauen.mjs", Path(mitlauf) / APP
    if not bauen.is_file():
        return [], ["Die Seite fehlt: Mitlauf/bau/seite/bauen.mjs gibt es nicht"]
    namen = liste_aus_bauen(lies(bauen))
    if not namen:
        return [], ["In bau/seite/bauen.mjs steht keine Liste der Dateien (baueApp), die Seite ist nicht geprüft"]
    da = {p.relative_to(app).as_posix() for p in app.rglob("*") if p.is_file()}
    maengel = [f"Datei der Seite fehlt oder ist leer: Mitlauf/{APP}/{n}. Zuerst node bauen.mjs" for n in namen if n not in da or not (app / n).stat().st_size]
    maengel += [f"Mitlauf/{APP}/{n} gehört nicht zur Seite, in bauen.mjs steht es nicht" for n in sorted(da - set(namen))]
    maengel += [f"{NUR_PC} steht in der Liste in bauen.mjs. Die Datei gehört nur an den PC" for n in namen if Path(n).name == NUR_PC]
    return namen, maengel


def ohne_kommentar(text):
    """Swift ohne Kommentare. Texte bleiben stehen, eine Adresse mit // darin ist kein Kommentar."""
    return re.sub(r'("(?:[^"\\\n]|\\.)*")|/\*[\s\S]*?\*/|//[^\n]*', lambda m: m[1] or "", text)


def eingebundene(datei):
    """Welche Module eine Swift-Datei einbindet, zum Beispiel {"Foundation", "Kern"}."""
    muster = r"^\s*(?:@\w+(?:\([^)]*\))?\s+)*(?:(?:public|package|internal|fileprivate|private)\s+)?import\s+(?:(?:struct|class|enum|protocol|typealias|func|let|var)\s+)?(\w+)"
    return set(re.findall(muster, ohne_kommentar(lies(datei)), re.M))


def ort_im_kern(mitlauf, ziel):
    """Der Ordner eines Ziels, so wie ihn Package.swift nennt. Ohne Angabe nimmt Swift Sources/<Name>."""
    m = re.search(rf'\.target\(\s*name:\s*"{ziel}"[^()]*?\bpath:\s*"([^"]+)"', ohne_kommentar(lies(Path(mitlauf) / KERNPAKET / "Package.swift")))
    return m[1] if m else f"Sources/{ziel}"


def paket(mitlauf):
    """(Produkte, Ziele) aus Package.swift des Kerns. Ohne Paket zwei leere Mengen."""
    p = Path(mitlauf) / KERNPAKET / "Package.swift"
    if not p.is_file():
        return set(), set()
    t = ohne_kommentar(lies(p))
    return set(re.findall(r'\.library\(\s*name:\s*"(\w+)"', t)), set(re.findall(r'\.target\(\s*name:\s*"(\w+)"', t))
