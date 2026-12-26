// „Deine Werte“: Nach dem Berichtigen auf eine frühere Zeit nennt „Zuletzt geändert … vorher …“ den jetzigen Wert statt des vorigen
// node beweis_2_zuletzt_geaendert.mjs [vorlage.html]   Ausgang 1 = Fehler da
import { beweis } from '../../beweise/lauf.mjs';
await beweis('„Zuletzt geändert“ in „Deine Werte“', `
const N="Kohlenhydrate zu Insulin",auf=()=>{S=start({ansicht:"einstellungen"});zeichne();k("werteblatt");k("wert",N)};
const setz=(g,wege)=>{auf();if(g)tipp(g);k("zeit","wert");wege.forEach(x=>k("vor",x));k("zeitok");k("wertspeichern");k("ja")};
const zeile=()=>{auf();const t=T.querySelector(".blatt").innerText.replace(/\\s+/g," ");return (t.match(/Zuletzt geändert: .*? g\\./)||["steht nicht da"])[0]};
const davor=()=>{const l=datenDatei().werte.filter(x=>x.name===N),ab=Date.parse(l.at(-1).ab);return [...l].reverse().find(x=>Date.parse(x.ab)<ab).zeilen[0][1]};
lage("normal");setz("8",[]);let z1=zeile();pruefe("10 g seit Testbeginn, 8 g ab jetzt","vorher 10 g (Datei: "+davor()+" g)",z1,/vorher 10 g/.test(z1));
setz("",["+1440"]);z1=zeile();pruefe("Beginn berichtigt: 8 g gelten schon seit gestern","vorher 10 g (Datei: "+davor()+" g)",z1,/vorher 10 g/.test(z1));
lage("normal");setz("9",[]);setz("8",[]);z1=zeile();pruefe("9 g vertippt, gleich danach 8 g ab derselben Zeit","vorher 10 g (Datei: "+davor()+" g)",z1,/vorher 10 g/.test(z1));
`);
