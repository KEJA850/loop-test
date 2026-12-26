"""T0, T6a: Was in den Abläufen (.github/workflows) nie stehen darf, weil derselbe Ordner auch im öffentlichen Projekt liegt. Gebraucht von dateien_pruefen.py (Prüfung 6) und zusammenstellen.py.
1. Kein Ablauf startet durch jemand Fremden. Erlaubt sind nur Starten von Hand, Hochschicken und Aufruf durch einen anderen Ablauf.
2. Die vier Abläufe mit Schlüsseln brechen im öffentlichen Projekt im ersten Schritt ab.
3. Alle übrigen nennen kein Secret und dürfen nur lesen."""
import re
from pathlib import Path

MIT_SCHLUESSELN = {"validate_secrets.yml", "add_identifiers.yml", "create_certs.yml", "build_loop.yml"}
ERLAUBTE_STARTS = {"workflow_dispatch", "workflow_call", "push"}
VON_FREMDEN = re.compile(r"\b(pull_request\w*|issue_comment)\b")
# Der erste Schritt, wörtlich. Ist nicht zu erkennen, in welchem Projekt er läuft, bricht er auch ab
NUR_PRIVAT = {"name": "Nur im privaten Projekt", "if": "${{ !github.event.repository.private }}", "run": 'echo "::error::Dieser Ablauf läuft nur im privaten Projekt."\nexit 1\n'}


def ohne_kommentar(text):
    return "\n".join(re.sub(r"(^|\s)#.*$", "", z) for z in text.split("\n"))


def liste(x):
    return [x] if isinstance(x, str) else list(x or [])


def gesichert(name, jobs, alle, gesehen=()):
    """Kommt vor allem anderen in diesem Teil der Schritt „Nur im privaten Projekt“?"""
    job = jobs[name]
    if job.get("steps") and job["steps"][0] == NUR_PRIVAT:
        return True
    ruft = str(job.get("uses", "")).split("/")[-1]
    if ruft in alle and ruft not in gesehen:
        andere = alle[ruft]["jobs"]
        return all(gesichert(n, andere, alle, (*gesehen, ruft)) for n in andere)
    # Ein Teil, der auf einen gesicherten wartet, startet nach dessen Abbruch nicht, außer er verlangt es ausdrücklich
    trotzdem = re.search(r"\b(always|failure|cancelled)\s*\(", str(job.get("if", "")))
    return not trotzdem and any(gesichert(n, jobs, alle, gesehen) for n in liste(job.get("needs")))


def maengel(ordner):
    """Gibt (Mängel, Hinweise). Ohne das Paket yaml geht nur die Suche im Text, das steht dann in den Hinweisen."""
    weg, hinweise = [], []
    texte = {p.name: p.read_text(encoding="utf-8") for p in sorted(Path(ordner).iterdir()) if p.is_file()}
    for name, text in texte.items():
        kurz = ohne_kommentar(text)
        weg += [f"{name}: „{w}“ darf in keinem Ablauf stehen, damit könnte ein Fremder ihn starten (T0)" for w in sorted(set(VON_FREMDEN.findall(kurz)))]
        if name not in MIT_SCHLUESSELN and re.search(r"\bsecrets\b", kurz):
            weg.append(f"{name}: nennt ein Secret. Das dürfen nur {', '.join(sorted(MIT_SCHLUESSELN))}")
    try:
        import yaml
    except ImportError:
        return weg, ["Abläufe nur als Text durchsucht, Python fehlt das Paket yaml"]
    alle = {}
    for name, text in texte.items():
        try:
            alle[name] = yaml.safe_load(text)
            alle[name]["jobs"].items()
        except Exception as e:
            weg.append(f"{name}: nicht lesbar, {type(e).__name__}")
            alle.pop(name, None)
    for name, ablauf in alle.items():
        an = ablauf.get("on", ablauf.get(True))
        starts = set(an) if isinstance(an, dict) else set(liste(an))
        weg += [f"{name}: startet durch „{s}“, erlaubt ist nur {', '.join(sorted(ERLAUBTE_STARTS))}" for s in sorted(starts - ERLAUBTE_STARTS) if not VON_FREMDEN.fullmatch(str(s))]
        if name in MIT_SCHLUESSELN:
            weg += [f"{name}: Der Teil {j} liefe auch im öffentlichen Projekt. Sein erster Schritt muss „{NUR_PRIVAT['name']}“ sein, wörtlich wie in ablaeufe_pruefen.py" for j in ablauf["jobs"] if not gesichert(j, ablauf["jobs"], alle)]
        elif ablauf.get("permissions") != {"contents": "read"} or any("permissions" in j for j in ablauf["jobs"].values()):
            weg.append(f"{name}: darf nur lesen. Oben im Ablauf muss stehen: permissions, contents: read. In keinem Teil etwas anderes")
    return weg, hinweise
