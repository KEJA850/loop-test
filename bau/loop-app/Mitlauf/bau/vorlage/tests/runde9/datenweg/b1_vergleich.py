"""Vergleicht zwei Stände der Datei: Nach einer reinen Bestätigung dürfen Werte und Uhr zu keiner Zeit anders sein als davor."""
import json, sys
from datetime import timedelta
sys.path.insert(0, sys.argv[2]); import app_daten as ad
r = json.load(open(sys.argv[1], encoding="utf-8")); a, b = (ad.lies(json.dumps(r[k])) for k in ("vorher", "nachher"))
A, B = ad.Rechner(a), ad.Rechner(b); t, ende, anders = a.beginn, ad._welt(a.erstellt) - timedelta(minutes=1), []
while t < ende:
    x, y = A.stand(t), B.stand(t)
    anders += [(t, n, x[n], y[n]) for n in x if x[n] != y[n]]; t += timedelta(minutes=30)
for n in sorted({n for _, n, *_ in anders}):
    l = [q for q in anders if q[1] == n]; print(f"  FEHLER {n}: von {l[0][0] + timedelta(hours=1):%d.%m. %H:%M} bis {l[-1][0] + timedelta(hours=1):%d.%m. %H:%M} gilt am PC jetzt {l[0][3]} statt {l[0][2]}")
zahl = lambda d: sum("fehlte ein Eintrag" in x.hinweis for x in ad.auswerten(d).ereignisse)
print(f"  Vergleiche, die der PC wegen „fehlte ein Eintrag oder war falsch“ nicht zählt: vorher {zahl(a)}, nachher {zahl(b)}, von {sum(x.loop is not None for x in ad.auswerten(b).ereignisse)}")
sys.exit(bool(anders))
