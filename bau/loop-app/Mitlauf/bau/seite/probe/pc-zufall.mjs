// Zufällige Klickwege am PC aufnehmen: node pc-zufall.mjs <Zieldatei> <Startzahl> <Wege> <Klicks je Weg>. Danach mit nachspielen.mjs über die Brücke
import { fileURLToPath } from 'node:url';
import { join, dirname } from 'node:path';
import { readFileSync } from 'node:fs';
const hier = dirname(fileURLToPath(import.meta.url)), [ziel, saat = 1, wege = 20, klicks = 40] = process.argv.slice(2);
process.env.AUFNAHME = ziel; process.env.ABSTAND = '60';
const { fuehreAus } = await import(new URL('../../../mitlauf-design/tests/beweise/chrome.mjs', import.meta.url));
const code = `await (async()=>{
let s=${+saat};const z=()=>{s=s*48271%2147483647;return s/2147483647},wahl=l=>l[Math.floor(z()*l.length)];
const LAGEN=["normal","normal","normal","alt","tief","hoch","steigt","sinkt3","niedrig","bluetooth","uhr","sommer","vergessen","luecke","null2","fehler"];
// Diese kommen oft vor, sonst bleibt der Zufall in der Tastatur hängen
const GEWICHT={taste:.25,vor:.5,abbrechen:.25,blattzurueck:.35,tab:.4,nein:.4,feld:.6,artzeigen:.3,essvor:.4,ja:3,fragen:3,zeitok:3,notizok:2,eintragen:2,oeffne:1.5,wertspeichern:3,fingerok:3,abbruchok:3,favok:3};
const NIE=["raus","sperren","rein","insel","gesendet","aussen","modus","design","bildwahl","bildweg","iphone","suchen","vorbereiten","zu","verbinden","schritt","schrittzurueck","strich"];
for(let n=0;n<${+wege};n++){LAGE.value=wahl(LAGEN);W=welt({lage:LAGE.value});S=start();JETZT=761;zeichne();
 for(let i=0;i<${+klicks};i++){sperrBis=0;const vorn=T.querySelector(".frage")||T.querySelector(".blatt")||T.querySelector(".teilen")||T;
  const l=[...vorn.querySelectorAll("[data-tu]")].filter(b=>!b.disabled&&!NIE.includes(b.dataset.tu));if(!l.length)break;
  const feld=vorn.querySelector&&vorn.querySelector("[data-eingabe]");
  if(feld&&!T.querySelector(".frage")&&z()<.2){feld.value=wahl(["Müsli & Obst","Die Kurve war weg.","","a <b>","  Rand  ","4 IE zu spät"]);feld.dispatchEvent(new Event("input",{bubbles:true}));continue}
  const g=l.map(b=>GEWICHT[b.dataset.tu]??1);let r=z()*g.reduce((a,b)=>a+b);l[Math.max(0,g.findIndex(x=>(r-=x)<0))].click()}}
return 1})()`;
const { konsole } = await fuehreAus(code);
const d = JSON.parse(readFileSync(ziel, 'utf8'));
console.log(d.wege.length, 'Wege,', d.wege.reduce((n, w) => n + w.schritte.length, 0), 'Klicks', JSON.stringify(d.warum), konsole.slice(0, 2));
