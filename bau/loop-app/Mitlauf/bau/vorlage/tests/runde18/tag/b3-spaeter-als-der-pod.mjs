// Verzögerter Bolus 10:01 für 4 Stunden, Pod um 10:31 gewechselt und notiert. Was danach kommt, kann ihn nicht mehr abbrechen, die Sätze sagen es trotzdem
import { beweis } from './gemein.mjs';
await beweis('Nach dem Podwechsel nennt die App das spätere Ereignis', `
globalThis.MIT_PROZENT=1;
const DANN={"Pause um 11:31":()=>pausiert(um(11,31)),"100 % weniger um 11:31":()=>weniger("100","0,5",um(11,31)),"nächster verzögerter Bolus um 11:31":()=>{const f=mahl("30","3",um(11,31),{verz:["1","1"]});fertig();return f}};
for(const [was,tu] of Object.entries(DANN)){lage("normal");leer();mahl("60","6",um(10,1),{verz:["3","4"]});fertig();const id=W.eintraege[0].id;podNotiz(um(10,31));const f=tu();oeffne(id);const e=bl();k("abbruch");const vor=bl().match(/Abgebrochen um (\\S+)/)[1];
 const falschF=/verzögerter Bolus von 10:01 abgebrochen/.test(f),falschE=/11:31/.test(e);pruefe(was,"Eintrag nennt nur 10:31, die Rückfrage behauptet nicht, dass das von 11:31 ihn abbricht","Rückfrage: "+f+" || Eintrag: "+e.slice(0,520)+" || vorgeschlagen: "+vor,!falschF&&!falschE)}
`);
