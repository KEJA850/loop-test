import { beweis } from './lauf.mjs';
await beweis('Fingertest zeigt Unterzucker, trotzdem steht da „keinen laufenden Bolus abbrechen“', `
const finger=(v,m)=>{k("fingertest");tipp(v);if(m){k("zeit","eintrag");while(S.vor<m)k("vor","+5");k("zeitok")}k("fingerok")};
const satz=()=>{const t=blattText();return (t.match(/Ändere wegen dieser Zahl nichts.*?Arztplan\\./)||[t.slice(0,120)])[0]};
const pr=(was)=>{const t=satz();pruefe(was+" (Heute sagt: "+(document.body.contains(T)?W.eintraege.find(e=>e.typ==="Zucker").wert:"")+" mg/dL)","kein Satz über das Abbrechen",t,!/abbrechen/.test(t))};
lage("alt");finger("63",0);k("oeffne",1);pr("Gegenprobe: Sensor liefert nichts, Fingertest 63 von jetzt, Eintrag von 10:42 geöffnet");
lage("hoch");mahl("45","4");k("fertig");finger("63",0);k("oeffne",W.eintraege.find(e=>e.du&&e.id>10).id);pr("Sensor zeigt HOCH, sie gibt 4 IE ab, prüft am Finger: 63. Dann öffnet sie die Dosis");
lage("alt");finger("45",20);k("oeffne",1);pr("Sensor liefert nichts, Fingertest 45 vor 20 Minuten, kein neuerer Wert, Eintrag von 10:42 geöffnet");`);
