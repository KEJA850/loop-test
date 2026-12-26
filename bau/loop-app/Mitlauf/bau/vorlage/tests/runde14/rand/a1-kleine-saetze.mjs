// Gegenproben zu rand-3, rand-5, rand-6, tag-4, tag-7 und tag-9
import { beweis } from '../tag/gemein.mjs';
await beweis('Kleine Sätze der Runde 14', `globalThis.MIT_PROZENT=1;
const t=s=>(T.querySelector(s)?.innerText||"").replace(/\\s+/g," "),unten=()=>t(".aktion");
lage("normal");k("tab","einstellungen");k("tipps");const LANG="Danach die ersten zwei Tage im Verlauf markieren. Nach Langzeitinsulin sagt dir dein Diabetesteam, wie viele Tage es sind.";pruefe("Damit nichts fehlt","bei „Länger ohne Pumpe“ und bei „Anderes Insulin im Pen“",t(".blatt").split(LANG).length-1,t(".blatt").split(LANG).length===3);
// Maximaler Bolus: überall dieselbe Quelle, die Pumpe
lage("normal");S=start();zeichne();k("tab","einstellungen");k("werteblatt");k("wert","Maximaler Bolus");tipp("25");pruefe("Maximaler Bolus 25 IE","Blatt und Hinweis nennen beide die Pumpe",t(".blatt").slice(0,220),/Gleich wie an der Pumpe\\./.test(t(".blatt"))&&/Steht es so an deiner Pumpe, stimmt es\\./.test(t(".warn"))&&!/Blatt deines Diabetesteams/.test(t(".blatt")));
// Menge passt nach dem Verschieben nicht: nur bitten, nicht verlangen
leer();mahl("60","6",um(10,41),{verz:["3","2"]});fertig();const id=neuest().id;oeffne(id);k("abbruch");k("zeit","abbruch");uhrStellen(um(11,21));k("zeitok");tipp("4");k("abbruchok");oeffne(id);k("aendern");zeitSetzen(um(10,11));k("fragen");pruefe("Beginn 30 Minuten früher, die Menge passt nicht mehr","„Wenn nicht, tipp danach“",fr(),/Stimmen Menge und Uhrzeit\\? Wenn nicht, tipp danach auf „Abbruch berichtigen“/.test(fr())&&!/ Tipp danach/.test(fr()));
// Dauer der Umstellung
for(const [p,d,soll] of [["100","0,75",true],["100","13",false],["50","0,75",false],["100","0,5",null]]){leer();k("eintragen");k("art","Pumpe");k("pumpe","Weniger");tipp(p);k("feld","dauer");tipp(d);zeitSetzen(um(9,1));const u=unten();pruefe(p+" % weniger, "+d+" h",soll===null?"geht":soll?"gesperrt mit dem Weg für die Pause":"gesperrt ohne ihn",u,soll===null?!q("fragen").disabled:q("fragen").disabled&&/War die Pause kürzer/.test(u)===soll)}
// 45 Minuten Pause ganz durchgespielt
leer();k("eintragen");k("art","Pumpe");k("pumpe","Mehr");tipp("20");k("feld","dauer");tipp("1");zeitSetzen(um(11,1));k("fragen");k("ja");k("eintragen");k("art","Pumpe");k("pumpe","Weniger");tipp("100");k("feld","dauer");tipp("1");zeitSetzen(um(9,1));k("fragen");k("ja");const i=neuest().id;oeffne(i);k("laeuft",i);uhrStellen(um(9,46));k("zeitok");k("ja");const p=D().pumpe.find(x=>x.id===String(i));pruefe("Pause 09:01 bis 09:46 vor einem „Mehr“","09:01 bis 09:46",p.beginn.slice(11,16)+" bis "+p.ende.slice(11,16),p.beginn.includes("09:01")&&p.ende.includes("09:46"));
// Tempo bei „Gegen Unterzucker“
const st=()=>S.hypo+" "+S.tempo+" "+!!S.tempoAuto;leer();k("eintragen");k("art","Nur Essen");tipp("15");k("hypo");k("essen");k("tempo","langsam");k("essenok");k("art","Mahlzeit");k("art","Korrektur");k("art","Nur Essen");pruefe("„langsam“ gewählt, Umweg","bleibt",st(),st()==="true langsam false");k("hypo");pruefe("danach von Hand aus","langsam bleibt",st(),st()==="false langsam false");
leer();k("eintragen");k("art","Nur Essen");tipp("15");k("hypo");k("art","Mahlzeit");k("art","Nur Essen");k("hypo");pruefe("ohne eigene Wahl, Umweg, dann aus","wieder normal",st(),st()==="false normal false");
// Große Anzeige: Satz passt überall ins Bild
for(const l of ["alt","tief","hoch","gesperrt"]){lage(l);S=start();zeichne();k("raus");k("insel");const e=T.querySelector(".insel.gross");pruefe("Große Anzeige, "+l,"Satz da, nichts läuft über",e.innerText.replace(/\\s+/g," "),/Schau in die Dexcom-App\\./.test(e.innerText)&&e.scrollWidth<=e.clientWidth+1&&e.scrollHeight<=e.clientHeight+1);k("insel");k("rein")}
`);
