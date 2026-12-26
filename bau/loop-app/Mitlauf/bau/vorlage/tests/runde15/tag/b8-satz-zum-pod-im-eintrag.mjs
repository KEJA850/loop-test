// Der Satz zum verstopften Pod steht auch im Eintrag, in beiden Reihenfolgen gleich, solange er zutrifft und der Eintrag jünger als 24 Stunden ist. Nichts Offenes, keine Marke, nie beim Pen
import { beweis } from './gemein.mjs';
await beweis('Verstopfter Pod: Satz im Eintrag', `
globalThis.MIT_PROZENT=1;const SATZ=/War der Pod da verstopft oder ausgefallen, kam diese Dosis vielleicht nicht ganz an\\. Kam nichts an, tipp im Eintrag auf („Eintrag ändern“ und „Nur Essen“|„Eintrag löschen“)\\. Weißt du es nicht, schreib Kevin eine Notiz\\. Halt dich an deinen Plan vom Diabetesteam\\./;
const null100=t=>{S=start();zeichne();k("eintragen");k("art","Pumpe");k("pumpe","Weniger");tipp("100");k("feld","dauer");tipp("1");zeitSetzen(t);k("fragen");const f=fr();k("ja");return f};
const dosis=()=>W.eintraege.find(e=>e.du),gelesen=()=>{oeffne(dosis().id);return bl()},listen=()=>{S=start();zeichne();const h=txt();k("tab","verlauf");return h+txt()};
for(const [wie,tu,beginn] of [["Pausiert ab 11:41",()=>pausiert(um(11,41)),/Um 11:41 begann eine Pause\\./],["100 % weniger ab 11:41",()=>null100(um(11,41)),/Um 11:41 war deine Basalrate auf 0\\./]])for(const kor of [0,1]){
 const d=()=>{mahl("45","4",um(11,21),{kor});fertig()};leer();d();tu();const a=gelesen(),l=listen();leer();tu();d();const b=gelesen();
 pruefe(wie+", "+(kor?"Korrektur":"Mahlzeit")+" 11:21","Satz, in beiden Reihenfolgen gleich, kein „nichts mehr zu tun“",a+(a===b?"":" ### "+b),a===b&&SATZ.test(a)&&beginn.test(a)&&(kor?/„Eintrag löschen“\\. Weißt/:/„Nur Essen“\\. Weißt/).test(a)&&!/nichts mehr zu tun|Noch offen/.test(a));
 pruefe("Heute und Verlauf dazu","keine Marke",/klären|noch eintragen|berichtigen/.test(l),!/klären|noch eintragen|berichtigen/.test(l))}
leer();mahl("45","4",um(11,21),{pen:1});fertig();pausiert(um(11,41));let t=gelesen();pruefe("Pen","kein Satz",t,!/Pod/.test(t)&&/nichts mehr zu tun/.test(t));
leer();mahl("45","4",um(8,0));fertig();pausiert(um(11,41));t=gelesen();pruefe("3,7 Stunden davor","kein Satz",t,!/Pod/.test(t));
leer();mahl("45","4",um(11,21));fertig();pausiert(um(11,41));wieder(um(12,1));tagSpaeter();t=gelesen();pruefe("einen Tag später","kein Satz mehr",t,!/Pod/.test(t)&&/nichts mehr zu tun/.test(t));
leer();mahl("45","4",um(11,21));fertig();pausiert(um(11,41));oeffne(W.eintraege.find(e=>e.typ==="Pumpe").id);k("loeschen");k("ja");t=gelesen();pruefe("Pause wieder gelöscht","Satz weg",t,!/Pod/.test(t));
leer();mahl("45","4",um(11,21));fertig();pausiert(um(11,31));wieder(um(11,36));let f=pausiert(um(11,41));t=gelesen();pruefe("Zweite Pause kurz danach","gilt die erste, die zweite Rückfrage nennt die Dosis nicht nochmal",f+" >>> "+t,/Um 11:31 begann eine Pause/.test(t)&&!/Pod/.test(f));
lage("normal");W.eintraege=[];zeichne();mahl("45","4",um(12,36));fertig();pausiert(um(12,38));t=gelesen();pruefe("Dosis mit Vergleich","Satz steht unter Loops Zahl",t,SATZ.test(t)&&/Loops Vorschlag/.test(t));
`);
