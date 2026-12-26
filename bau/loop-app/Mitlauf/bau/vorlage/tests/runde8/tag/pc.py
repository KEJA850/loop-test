# python -B -X utf8 pc.py <Ordner loop-auswertung> <datei.json>  -> je Eintrag ab Nr. 11: zaehlt der Vergleich, warum nicht, PC-Zahl
import sys, json
sys.path.insert(0, sys.argv[1]); import app_daten as ad
e = ad.auswerten(ad.lies(open(sys.argv[2], encoding="utf8").read()))
print(json.dumps([{"id": x.id, "zaehlt": x.zaehlt, "hinweis": x.hinweis, "app": x.loop, "pc": x.nachgerechnet} for x in e.ereignisse if int(x.id) > 10], ensure_ascii=False))
