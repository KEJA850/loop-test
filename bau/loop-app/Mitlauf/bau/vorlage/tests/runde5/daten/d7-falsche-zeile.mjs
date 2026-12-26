import { beweis } from '../../beweise/lauf.mjs';
const VOR = String.raw`const kb=(t,x)=>{sperrBis=0;const b=[...T.querySelectorAll('.blatt [data-tu="'+t+'"],.teilen [data-tu="'+t+'"],.frage [data-tu="'+t+'"]')].find(e=>x===undefined||e.dataset.w===x);if(!b||b.disabled)throw Error("Knopf fehlt: "+t);b.click()},glatt=s=>String(s).replace(/<br>/g," ").replace(/<[^>]*>/g,"").replace(/\s+/g," "),gew=()=>[...T.querySelectorAll(".blatt .feld[aria-pressed=true]")].map(e=>e.innerText.replace(/\s+/g," ")).join(" + ")||"kein Feld";`;
await beweis('Werte ändern: Nach Speichern und "Zurück" ist eine andere Uhrzeit gewählt', VOR + String.raw`
const wahl=()=>gew().split(" + ")[0];
lage("normal");k("tab","einstellungen");k("werteblatt");k("wert","Basalrate");k("zeileneu");tipp("0,90");for(let i=0;i<16;i++)k("ab","-30");k("zeit","wert");k("zeitok");
const vorher=wahl();k("wertspeichern");k("nein");pruefe("Basalrate, gewählte Zeile nach Zurück",vorher,wahl(),wahl()===vorher);
k("zeileweg");pruefe("Zeile weg: die neue Zeile ab 04:00 ist weg, 06:00 bleibt","00:00 und 06:00",S.zeilen.map(x=>uhrzeit(x[0])+" "+x[1]).join(", "),S.zeilen.some(x=>x[0]===360));
lage("normal");k("tab","einstellungen");k("werteblatt");k("wert","Korrekturbereich");k("zeileneu");tipp("90");k("feld","3");tipp("108");k("zeileneu");tipp("126");k("feld","5");tipp("135");for(let i=0;i<20;i++)k("ab","-30");k("zeit","wert");k("zeitok");
const v2=S.zeilen[+S.feld].join(" ");k("wertspeichern");k("nein");pruefe("Korrekturbereich mit drei Uhrzeiten, gewählte Zeile nach Zurück",v2,S.zeilen[+S.feld].join(" "),S.zeilen[+S.feld].join(" ")===v2);`);
