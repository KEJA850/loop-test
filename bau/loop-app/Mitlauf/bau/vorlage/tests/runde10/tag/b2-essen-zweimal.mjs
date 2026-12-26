import { beweis } from './lauf.mjs';
await beweis('Dosis zum selben Essen in zwei Teilen: Die Gramm zählen doppelt, die Rückfrage nennt sie nicht', `
for(const min of [25,45]){lage("normal");mahl("60","3",min);k("fertig");const u=uhr(JETZT-min),f=mahl("60","3"),t=glatt(f.titel+" / "+f.text);k("fertig");const g=datenDatei().eintraege.filter(e=>+e.id>10).reduce((s,e)=>s+(e.gramm||0),0);
pruefe("60 g und 3 IE um "+u+", jetzt der Rest: nochmal 60 g und 3 IE als Mahlzeit. In der Datei "+g+" g","Rückfrage sagt, dass um "+u+" schon 60 g eingetragen sind",t,new RegExp(u+"[^/]*60.g").test(t));}
lage("normal");k("eintragen");k("art","Nur Essen");tipp("60");vor(25);k("fragen");const h=glatt(mahl("60","3").text);pruefe("Gegenprobe: das Essen steht als „Nur Essen“ da","Rückfrage nennt es",h,/60.g ohne Insulin/.test(h));`);
