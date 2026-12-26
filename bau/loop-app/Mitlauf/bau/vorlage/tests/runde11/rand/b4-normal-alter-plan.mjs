// Neue Basalrate gilt seit heute 12:41. Danach eine Umstellung von letzter Nacht nachtragen: „normal um 00:41“ nennt die neue Rate, damals galt die alte.
import { beweis } from './lauf.mjs';
await beweis('„normal um …“ und „Stimmt das?“ bei einer Umstellung vor der letzten Änderung', `
const zurueckstellen=m=>{k('zeit','eintrag');for(let i=0;i<Math.floor(m/60);i++)k('vor','+60');for(let i=0;i<(m%60)/5;i++)k('vor','+5');k('zeitok')};
const text=()=>T.querySelector('.blatt').innerText.replace(/\\s+/g,' ');
lage('normal');k('tab','einstellungen');k('werteblatt');k('wert','Basalrate');k('feld','0');tipp('0,6');k('zeit','wert');k('zeitok');k('wertspeichern');k('ja');k('blattzurueck');k('tab','heute');
k('eintragen');k('art','Pumpe');k('pumpe','Weniger');tipp('0,7');k('feld','dauer');tipp('1');zurueckstellen(12*60);
const d=datenDatei().werte.filter(x=>x.name==='Basalrate').map(x=>x.ab.slice(0,16)+': '+x.zeilen[0][1]).join(' | ');
let x=text().match(/normal um \\d\\d:\\d\\d \\d+,\\d\\d/)?.[0]||text();pruefe('Basalrate, in der Datei: '+d,'normal um 00:41 0,80',x,/0,80,?$/.test(x));
x=(text().match(/[\\d,]+ ist nicht weniger als normal[^?]*\\?[^?]*\\?/)||text().match(/[\\d,]+ ist nicht weniger[^?]*\\?/)||['keine Warnung'])[0];pruefe('„Weniger“ 0,70 statt damals 0,80','keine Warnung',x,x==='keine Warnung');
`);
