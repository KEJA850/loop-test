import { beweis } from './lauf.mjs';
await beweis('rand-4, Zusatz: maximale Basalrate und Pumpenuhr von damals', `
const text=()=>T.querySelector('.blatt').innerText.replace(/\\s+/g,' ');const zur=m=>{k('zeit','eintrag');for(let i=0;i<Math.floor(m/60);i++)k('vor','+60');k('zeitok')};
lage('normal');const alt=wertText('Maximale Basalrate');k('tab','einstellungen');k('werteblatt');k('wert','Maximale Basalrate');k('feld','0');tipp('0,9');k('zeit','wert');k('zeitok');k('wertspeichern');k('ja');k('blattzurueck');k('tab','heute');
k('eintragen');k('art','Pumpe');k('pumpe','Mehr');k('prozent');tipp('50');k('feld','dauer');tipp('1');zur(12*60);
const w1=T.querySelector('.warn')?.innerText||'keine Warnung';pruefe('Maximale Basalrate bisher '+alt+', seit jetzt 0,9. Mehr 50 % von 00:41','keine Warnung, damals galt die alte Grenze',w1,w1==='keine Warnung');
lage('normal');W.uhrAlt.push({wert:60,bis:JETZT,eingabe:JETZT});W.pumpenuhr={gleich:false,seit:JETZT,abstand:60-420};W.werte.Basalrate=[[0,'0,80'],[360,'0,95']];
k('eintragen');k('art','Pumpe');k('pumpe','Weniger');tipp('0,9');k('feld','dauer');tipp('1');zur(4*60);
const x=text().match(/normal um \\d\\d:\\d\\d \\d+,\\d\\d/)?.[0];pruefe('Pumpenuhr seit jetzt 7 h zurueck, Umstellung um 08:41, Plan ab 06:00 0,95','normal um 08:41 0,95',x,/0,95/.test(x||''));
`);
