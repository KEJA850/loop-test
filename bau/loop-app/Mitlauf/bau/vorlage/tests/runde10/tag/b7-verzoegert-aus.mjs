import { beweis } from './lauf.mjs';
await beweis('„Teil verzögert abgegeben“ beim Ändern ausgeschaltet: Die Rückfrage sagt nicht, was wegfällt', `
for(const ab of [false,true]){lage("normal");verz("50","6","3","2",60);k("fertig");const id=W.eintraege[0].id;if(ab){k("oeffne",id);k("abbruch");tipp("3,9");k("abbruchok")}k("oeffne",id);k("aendern");if(!q("verz")){pruefe("mit Abbruch","Schalter nicht da","ist nicht da",true);continue}k("verz");k("fragen");const t=glatt(S.frage.text);k("ja");
pruefe((ab?"Bolus mit eingetragenem Abbruch":"Verzögerter Bolus")+", danach steht in der Datei "+E(id).dosis+" IE, verzoegert "+JSON.stringify(E(id).verzoegert),"nennt „nicht mehr verzögert“"+(ab?" und den Abbruch":""),t,/verzögert/i.test(t)&&(!ab||/Abbruch|abgebrochen/.test(t)));}`);
