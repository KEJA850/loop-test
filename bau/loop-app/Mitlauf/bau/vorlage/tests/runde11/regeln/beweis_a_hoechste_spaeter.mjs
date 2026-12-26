// „Mehr“ in Prozent: Der Hinweis zur maximalen Basalrate schaut nur auf die normale Rate beim Beginn, nicht auf die höhere Rate, die später in derselben Umstellung gilt.
// node beweis_a_hoechste_spaeter.mjs <vorlage.html>   Ausgang 1 = Fehler da, 0 = weg
import { pathToFileURL } from 'node:url'; import { resolve, dirname, join } from 'node:path';
const vorlage = resolve(process.argv[2]), { fuehreAus } = await import(pathToFileURL(resolve(process.argv[3] || join(dirname(vorlage), 'tests/beweise'), 'chrome.mjs')));
const { wert, konsole } = await fuehreAus(`
W.werte.Basalrate=[[0,"0,60"],[360,"1,20"]];W.werte["Maximale Basalrate"]=[[0,"2,00"]];
const aus=[];for(const [vor,std] of [[421,"2"],[361,"2"]]){S=start({ansicht:"heute",blatt:"eintragen",art:"Pumpe",pumpe:"Mehr",prozent:true,rate:"95",dauer:std,vor});zeichne();aus.push([zeitVon(JETZT-vor),std,falsch(S),warnung(S),T.innerText.includes("Deine Pumpe gibt höchstens")]);}aus`, vorlage);
konsole.forEach(k => console.log('KONSOLE', k));
console.log('Normale Rate 0,60, ab 06:00 Uhr 1,20. Maximale Basalrate 2,00. „Mehr 95 %“ wären 1,17 und ab 06:00 Uhr 2,34 IE/h, gerechnet und abgegeben werden dort 2,00.');
for (const w of wert) console.log(`  Beginn ${w[0]}, ${w[1]} h: Hinweis ${w[4] ? 'da: ' + w[3] : 'FEHLT'}${w[2] ? ' | gesperrt: ' + w[2] : ''}`);
process.exitCode = wert[0][4] ? 0 : 1;
