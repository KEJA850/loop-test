"""Liest aus bau/seite/regeln.js, welche Aktionen es gibt und was sich ein offenes Blatt merkt. Dort wird nichts geändert.

Nur so viel JavaScript, wie dafür nötig ist: Klammern, Zeichenketten, Vorlagen mit ${…} und Kommentare.
"""
import os
import re

SEITE = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "seite")


def lies(name):
    return open(os.path.join(SEITE, name), encoding="utf-8").read()


def ebenen(text, von=0):
    """Gibt je Zeichen (Stelle, Zeichen, Tiefe) aus, ohne den Inhalt von Zeichenketten und Kommentaren."""
    tiefe, kette, vorlagen, j = 0, None, [], von
    while j < len(text):
        c = text[j]
        if kette:
            if c == "\\":
                j += 2
                continue
            if kette == "`" and text.startswith("${", j):
                vorlagen.append(tiefe)
                kette, tiefe, j = None, tiefe + 1, j + 2
                continue
            if c == kette:
                kette = None
            j += 1
            continue
        if text.startswith("//", j):
            j = text.find("\n", j) if "\n" in text[j:] else len(text)
            continue
        if text.startswith("/*", j):
            j = text.index("*/", j) + 2
            continue
        if c in "\"'`":
            kette = c
        elif c in "([{":
            tiefe += 1
        elif c in ")]}":
            tiefe -= 1
            if vorlagen and c == "}" and tiefe == vorlagen[-1]:
                vorlagen.pop()
                kette, j = "`", j + 1
                continue
        yield j, c, tiefe
        j += 1


def objekt(text, stelle):
    """Der Text von `{` an dieser Stelle bis zur passenden `}`."""
    for j, c, tiefe in ebenen(text, stelle):
        if tiefe == 0:
            return text[stelle:j + 1]
    raise ValueError("Klammer geht nicht zu")


def schluessel(o):
    """Die Namen auf der obersten Ebene von {…}, auch die kurze Form {a, b}."""
    innen, teile, von = o[1:-1], [], 0
    for j, c, tiefe in ebenen(innen):
        if c == "," and tiefe == 0:
            teile.append(innen[von:j])
            von = j + 1
    teile.append(innen[von:])
    ohne = [re.sub(r"^(\s|//[^\n]*\n|/\*.*?\*/)*", "", t, flags=re.S) for t in teile]
    return {m.group(1) for t in ohne if (m := re.match(r"(\w+)\s*(?::|$)", t))}


def aktionen():
    """(Aktionen der Seite, Aktionen nur am PC, Knöpfe, zu denen es keine Aktion gibt)"""
    regeln, gespielt = lies("regeln.js"), lies("gespielt.js")
    seite = schluessel(objekt(regeln, regeln.index("const TU = {") + 11))
    pc = schluessel(objekt(gespielt, gespielt.index("const NUR_PC = {") + 15))
    knoepfe = set(re.findall(r'data-tu="(\w+)"', regeln)) | set(re.findall(r'\bschalter\("(\w+)"', regeln))
    return seite, pc, knoepfe - seite - pc


def blattfelder():
    """Jedes Feld aus `start()` und jedes, das irgendwo in `S` angelegt wird."""
    text, felder = lies("regeln.js"), set()
    for m in re.finditer(r'\b(?:start|spring)\(\{|\bauf\("\w+", \{|Object\.assign\(S, \{|const start = m => \(\{', text):
        felder |= schluessel(objekt(text, m.end() - 1))
    felder |= set(re.findall(r"\b[Ss]\.(\w+)\s*(?:=(?![=>])|\?\?=|\|\|=|\+\+|--)", text))
    for m in re.finditer(r"\[((?:S\.\w+(?:,\s*)?)+)\]\s*=(?!=)", text):
        felder |= set(re.findall(r"S\.(\w+)", m.group(1)))
    felder |= set(re.findall(r'"(\w+)"', re.search(r"const umFeld = [^;]*;", text).group(0)))      # S[umFeld(S)] = …
    return felder


def zeitfelder():
    """Was `ZEITFELDER` als „vor so vielen Minuten“ führt, als Name oder Teil.Name."""
    text = lies("regeln.js")
    zeile = re.search(r"const ZEITFELDER = (\[.*\]);", text).group(1)
    return {(teil + "." if teil else "") + f for teil, liste in re.findall(r'\["(\w*)", \[([^\]]*)\]\]', zeile) for f in re.findall(r'"(\w+)"', liste)}


def rueckfragen():
    return set(re.findall(r'\btu: "(\w+)"', lies("regeln.js")))


def blaetter():
    text = lies("regeln.js")
    return set(re.findall(r'\bblatt: "(\w+)"', text)) | set(re.findall(r'\bauf\("(\w+)"', text)) | set(re.findall(r'\bS\.blatt = "(\w+)"', text))


if __name__ == "__main__":
    for f in (aktionen, blattfelder, zeitfelder, rueckfragen, blaetter):
        print(f.__name__, f())
