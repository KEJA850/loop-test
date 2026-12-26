// „Eintragen“, zuerst „Teil verzögert abgegeben“, dann die Mengen: App verlassen oder „Abbrechen“ wirft das Getippte ohne Frage weg.
// T17: „Gesichert wird erst, wenn sie etwas getippt … hat“, T18a: „‚Eingabe verwerfen?‘ beim Abbrechen“
import { beweis } from './lauf.mjs';
await beweis('Verzögert zuerst getippt, dann verlassen oder abgebrochen', `
const los=()=>{lage('normal');k('eintragen');k('verz');tipp('3');k('feld','std');tipp('2')};
los();const vor=S.spaeter+' IE später, '+S.std+' h';k('raus');k('rein');
pruefe('App kurz verlassen, getippt war: '+vor,'steht noch da',S.blatt?S.spaeter+' / '+S.std:'Blatt zu, alles weg',S.blatt==='eintragen'&&S.spaeter==='3'&&S.std==='2');
los();k('abbrechen');pruefe('„Abbrechen“','fragt „Eingabe verwerfen?“',S.frage?S.frage.titel:'keine Frage, Blatt zu',!!S.frage);
los();k('feld','kh');tipp('4');k('raus');k('rein');pruefe('Gegenprobe: mit Gramm bleibt es',"bleibt",S.blatt?'bleibt':'weg',S.blatt==='eintragen');
`);
