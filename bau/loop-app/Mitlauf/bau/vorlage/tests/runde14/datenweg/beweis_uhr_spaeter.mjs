// Pumpe geht 5 Minuten vor. Das iPhone springt um 1 Stunde, sie stellt die Pumpe später um und trägt es dort ein, wo die App es sagt.
// node beweis_uhr_spaeter.mjs [vorlage.html]   Ausgang 1 = Fehler da
import { readFileSync } from 'node:fs'; import { join, dirname, resolve } from 'node:path'; import { fileURLToPath, pathToFileURL } from 'node:url';
const B = resolve(dirname(fileURLToPath(import.meta.url)), '../../beweise');
const { fuehreAus } = await import(pathToFileURL(join(B, 'chrome.mjs')).href);
const helfer = readFileSync(join(B, 'helfer.js'), 'utf8');
const code = helfer + `
await (async()=>{
 const uhrStaende=()=>datenDatei().pumpenuhr.map(u=>u.abstand+" ab "+u.ab.slice(0,16)+" (eingetragen "+u.eingabe.slice(0,16)+")").join(" | "), aus=[];
 lage("sommer"); W.pumpenuhr={gleich:false,seit:null,abstand:5}; zeichne();      // vor der Umstellung ging die Pumpe 5 Minuten vor, jetzt zeigt sie 11:46 statt 12:41
 aus.push(["Datei vorher",uhrStaende()]);
 k("pumpenuhr","nein"); aus.push(["Hinweis, 'Nein, eine andere', vorgewählt",T.querySelector(".zeitwahl b").innerText]); k("zeitok");
 aus.push(["Fenster danach",S.frage?txt().match(/Stellst du die Pumpe später um.*?Uhrzeit\\./)?.[0]:"kein Fenster"]); if(S.frage)k("ja");
 // Am Nachmittag stellt sie die Pumpe eine Stunde vor, sie zeigt wieder 5 Minuten mehr als das iPhone
 k("tab","einstellungen"); k("pumpenuhrblatt"); aus.push(["Blatt sagt",txt().match(/Bis 2 Minuten.*?(genau ein|dafür nichts)\\./)[0]]);
 k("pumpenuhr","nein"); S.vor=-5; zeichne(); aus.push(["eingestellt",T.querySelector(".zeitwahl b").innerText]); k("zeitok");
 aus.push(["Frage",T.querySelector(".blattkopf h3").innerText+" vorgewählt: "+T.querySelector(".zeitwahl b").innerText.replace(/\\n/g," ")]); k("zeitok"); aus.push(["Meldung danach",(S.frage?S.frage.titel+": "+S.frage.text.replace(/<[^>]*>/g," "):S.meldung)]); if(S.frage)k("ja");
 aus.push(["Datei nachher",uhrStaende()]);
 const l=datenDatei().pumpenuhr.at(-1); return {aus,ab:l.ab,eingabe:l.eingabe,beginn:datenDatei().test_beginn};
})()`;
const { wert, konsole } = await fuehreAus(code, process.argv[2] || join(B, '../../vorlage.html'));
konsole.forEach(k => console.log('KONSOLE', k)); wert.aus.forEach(([a, b]) => console.log(a + ': ' + b));
const falsch = wert.ab === wert.beginn; console.log(falsch ? 'FEHLER: Die neue Pumpenzeit gilt jetzt rückwirkend für den ganzen Test, auch für die Zeit vor der Umstellung.' : 'gut: Die neue Pumpenzeit gilt nicht ab Testbeginn.'); process.exitCode = falsch || konsole.length ? 1 : 0;
