import { beweis } from './lauf.mjs';
await beweis('Abbruch falsch eingetragen: Zeit nicht zu sehen und nicht zu berichtigen, Menge wird falsch aufgeteilt', `

lage("normal");verz("50","6","3","2",60);k("fertig");const id=W.eintraege[0].id;k("oeffne",id);k("abbruch");tipp("3,9");k("abbruchok"); // Zeit vergessen, steht auf 12:41
k("oeffne",id);const b=blattText();
pruefe("Eintrag nach dem Abbruch","sagt, dass und wann er abgebrochen wurde",b.slice(60),/abgebrochen/i.test(b)&&/12:41/.test(b));
const kn=[...T.querySelectorAll(".blatt .rumpf button")].map(x=>x.innerText.trim()).join(", ");
pruefe("Knöpfe im Eintrag","ein Weg, die Abbruchzeit zu berichtigen",kn,/[Aa]bbruch|abgebrochen/.test(kn));
if(q("abbruch")){k("abbruch");tipp("3,4");k("abbruchok")}else{k("aendern");tipp("3,4");k("fragen");k("ja")}const v=E(id);
pruefe("Menge von 3,9 auf 3,4 berichtigt (geplant 3,0 sofort)","später 0,4","dosis "+v.dosis+", spaeter "+v.verzoegert.spaeter,v.dosis===3.4&&v.verzoegert.spaeter===0.4);
k("oeffne",id);k("aendern");let zu=!q("feld","std");if(!zu){k("feld","std");tipp("3");zu=q("fragen").disabled;if(!zu){k("fragen");k("ja")}}const w1=E(id).verzoegert.abgebrochen;
pruefe("„Verteilt über“ auf 3 h gestellt, jetzt ist 12:41","kein Abbruch in der Zukunft",zu?"nicht möglich":w1,zu||w1<=iso(JETZT));`);
