import { beweis } from './lauf.mjs';
await beweis('Lage „Speichern klappt beim ersten Mal nicht“: nur eine neue Dosis meldet den Fehler', `
lage("fehler");k("eintragen");tipp("45");k("feld","dosis");tipp("4");k("fragen");k("ja");pruefe("Gegenprobe: Dosis","„Nicht gespeichert“",S.frage?.titel,S.frage?.titel==="Nicht gespeichert");
const probe=(n,tun)=>{lage("fehler");tun();pruefe(n,"„Nicht gespeichert“",S.frage?S.frage.titel:"„"+S.meldung+"“",/Nicht gespeichert/.test(S.frage?.titel||""))};
probe("Pumpe pausiert",()=>pause());probe("Nur Essen",()=>{k("eintragen");k("art","Nur Essen");tipp("15");k("fragen")});probe("Dosis von 4,0 auf 3,0 geändert",()=>{k("oeffne",1);k("aendern");tipp("3");k("fragen");k("ja")});probe("Eintrag gelöscht",()=>{k("oeffne",1);k("loeschen");k("ja")});`);
