"""Wie viel geht verloren? 90 Tage, Pumpe am 30.3. auf Sommerzeit gestellt (richtig notiert), am 18.4. nur bestätigt: So wie die Vorlage es schreibt."""
import json, sys
from datetime import datetime, timedelta
sys.path.insert(0, sys.argv[1]); import testdaten_app as T, app_daten as ad
d = T.erzeuge(90); neu = json.loads(json.dumps(d)); jetzt = "2027-04-18T18:00:00+02:00"
neu["pumpenuhr"] += [{"abstand": 60, "ab": neu["pumpenuhr"][-1]["ab"], "eingabe": jetzt}, {"abstand": 120, "ab": jetzt, "eingabe": jetzt}]
for name, x in (("richtig", d), ("nach der Bestätigung", neu)):
    e = ad.auswerten(ad.lies(json.dumps(x))); v = [q for q in e.ereignisse if q.loop is not None]
    s = [q for q in v if q.zeit >= datetime(2027, 3, 30, 10)]
    print(f"{name}: seit dem Umstellen {len(s)} Vorschläge, davon nicht gewertet wegen „fehlte ein Eintrag oder war falsch“: {sum('fehlte ein Eintrag' in q.hinweis for q in s)}")
