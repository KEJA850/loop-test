import { beweis } from './lauf.mjs';
await beweis('Zweiter verzögerter Bolus, während der erste noch läuft: An der DASH geht das nur, wenn der erste abgebrochen wird. Die App zählt beide ganz', `
lage("normal");verz("60","6","4","4",60);k("fertig");const f=glatt(verz("30","4","3","2",0));
const d=datenDatei().eintraege.filter(e=>+e.id>10).map(e=>e.zeit.slice(11,16)+": "+e.dosis+" IE, davon "+e.verzoegert.spaeter+" über "+e.verzoegert.dauer_h+" h, abgebrochen: "+e.verzoegert.abgebrochen);
pruefe("11:41 6 IE, davon 4 über 4 h. 12:41 noch ein verzögerter Bolus. In der Datei: "+d.join(" | "),"Hinweis wie bei der Pause: der erste ist abgebrochen",f,/abgebrochen/.test(f));
lage("normal");verz("60","6","4","4",60);k("fertig");const g=glatt(mahl("30","4").text);pruefe("Gegenprobe: normaler Bolus daneben ist an der DASH erlaubt","kein Hinweis",g,!/abgebrochen/.test(g));`);
