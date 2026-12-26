import { beweis } from './lauf.mjs';
await beweis('Erster Start: Die Frage nach der Uhr an der Pumpe kommt nie, in der Datei steht trotzdem „wie am iPhone“', `
document.querySelector('#sprung [data-i="'+SPRUNG.findIndex(x=>x[0]==="Erster Start")+'"]').click();
const seiten=[],merk=()=>seiten.push(txt());merk();k("schritt");merk();k("insulin","Fiasp");k("schritt");merk();
const werte={"Basalrate":["0,8"],"Kohlenhydrate zu Insulin":["10"],"Korrekturfaktor":["45"],"Korrekturbereich":["100","110"],"Sicherheitsgrenze":["80"],"Maximaler Bolus":["10"],"Maximale Basalrate":["3"]};
for(const [n,v] of Object.entries(werte)){k("wert",n);v.forEach((x,j)=>{k("feld",String(j));tipp(x)});k("wertspeichern")}
merk();k("pumpenuhrblatt");merk();k("pumpenuhr","ja");merk();k("schritt");merk();k("schritt");merk();await w(1700);merk();k("tab","verlauf");merk();k("tab","daten");merk();k("tab","heute");merk();
const da=seiten.findIndex(t=>/dieselbe Uhrzeit wie dein iPhone|Wie spät ist es an der Pumpe/.test(t));
pruefe("Ganze Einrichtung bis „Fertig eingerichtet.“, danach alle Reiter ("+seiten.length+" Bildschirme)","einmal die Frage „Zeigt deine Pumpe dieselbe Uhrzeit wie dein iPhone?“ (Umbauplan Zeile 94, 289, 589)",da<0?"kommt nie, Datei: "+JSON.stringify(datenDatei().pumpenuhr):"Bildschirm "+(da+1),da>=0);`);
