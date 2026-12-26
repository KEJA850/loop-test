"""Liest und schreibt Xcodes Projektdatei (altes Plist-Format) ohne Zusatzpakete, auf Linux, Mac und Windows."""
import re
from pathlib import Path
ZEICHEN = re.compile(r'\s+|//[^\n]*|/\*.*?\*/', re.S); WORT = re.compile(r'[A-Za-z0-9_$/:.\-]+')

def lesen(text):
    i = 0
    def weiter():
        nonlocal i
        while (m := ZEICHEN.match(text, i)): i = m.end()
    def wert():
        nonlocal i
        weiter(); c = text[i]
        if c == "{":
            i += 1; d = {}
            while True:
                weiter()
                if text[i] == "}": i += 1; return d
                k = wert(); weiter(); assert text[i] == "=", text[i - 40:i + 40]; i += 1; d[k] = wert(); weiter(); assert text[i] == ";", text[i - 40:i + 40]; i += 1
        if c == "(":
            i += 1; l = []
            while True:
                weiter()
                if text[i] == ")": i += 1; return l
                l.append(wert()); weiter()
                if text[i] == ",": i += 1
        if c == '"':
            j = i + 1; aus = []
            while text[j] != '"':
                if text[j] == "\\": aus.append({"n": "\n", "t": "\t"}.get(text[j + 1], text[j + 1])); j += 2
                else: aus.append(text[j]); j += 1
            i = j + 1; return "".join(aus)
        m = WORT.match(text, i); assert m, text[i - 40:i + 40]; i = m.end(); return m[0]
    r = wert(); weiter(); assert i == len(text), "Rest hinter der Projektdatei"; return r

def schreiben(w, tief=0):
    t = "\t" * tief
    if isinstance(w, dict): return "{\n" + "".join(f"{t}\t{schreiben(k)} = {schreiben(v, tief + 1)};\n" for k, v in w.items()) + t + "}"
    if isinstance(w, list): return "(\n" + "".join(f"{t}\t{schreiben(v, tief + 1)},\n" for v in w) + t + ")"
    if re.fullmatch(r"[A-Za-z0-9_./]+", w): return w
    return '"' + w.replace("\\", "\\\\").replace('"', '\\"').replace("\n", "\\n").replace("\t", "\\t") + '"'

class Projekt:
    def __init__(s, pfad): s.pfad = Path(pfad); s.d = lesen(s.pfad.read_text(encoding="utf-8")); s.o = s.d["objects"]
    def sichern(s): s.pfad.write_text("// !$*UTF8*$!\n" + schreiben(s.d) + "\n", encoding="utf-8", newline="\n")
    def ziel(s, name):
        z = [(k, v) for k, v in s.o.items() if v["isa"] == "PBXNativeTarget" and v["name"] == name]
        if len(z) != 1: raise SystemExit(f"::error::Ziel {name} {len(z)}-mal im Projekt")
        return z[0]
    def phasen(s, name, isa): return [(p, s.o[p]) for p in s.ziel(name)[1]["buildPhases"] if s.o[p]["isa"] == isa]
    def neu(s, art, **werte):
        """neue Kennung, bei jedem Lauf dieselbe"""
        import hashlib
        k = hashlib.sha256(repr((art, sorted(werte.items(), key=str))).encode()).hexdigest()[:24].upper(); s.o[k] = {"isa": art, **werte}; return k
    def dateiname(s, buildfile):
        r = s.o[s.o[buildfile].get("fileRef") or s.o[buildfile].get("productRef")]; return (r.get("path") or r.get("name") or r.get("productName", "")).split("/")[-1]
    def pfad_von(s, buildfile): return s.o.get(s.o[buildfile].get("fileRef", ""), {}).get("path", "")
    def produkte(s, name):
        """eingebundene Pakete. Es zählt nur, was an beiden Stellen steht: beim Ziel und in der Phase, die es dazubindet"""
        gebunden = [s.o[f]["productRef"] for _, p in s.phasen(name, "PBXFrameworksBuildPhase") for f in p["files"] if "productRef" in s.o[f]]
        return [s.o[k]["productName"] for k in s.ziel(name)[1].get("packageProductDependencies", []) if k in gebunden]
    def quellen(s, name): return [s.dateiname(f) for _, p in s.phasen(name, "PBXSourcesBuildPhase") for f in p["files"]]
    def eingebaut(s, name): return [s.dateiname(f) for _, p in s.phasen(name, "PBXCopyFilesBuildPhase") for f in p["files"]]
    def haengt_an(s, name): return [s.o[s.o[d]["target"]]["name"] for d in s.ziel(name)[1]["dependencies"] if "target" in s.o[d]]
    def einstellungen(s, liste, konfig): return next(s.o[c] for c in s.o[liste]["buildConfigurations"] if s.o[c]["name"] == konfig)
