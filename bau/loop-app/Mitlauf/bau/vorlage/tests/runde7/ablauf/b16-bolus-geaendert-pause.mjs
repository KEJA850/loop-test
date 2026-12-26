import { beweis } from './lauf.mjs';
await beweis('Pause ist notiert, danach wird ein Bolus zu einem verzögerten geändert', `
const pause=()=>{W.eintraege.unshift({id:70,typ:"Pumpe",art:"Pausiert",zeit:rund(JETZT-30),eingabe:JETZT-30,text:"",bis:JETZT-10,endeEingabe:JETZT-10});zeichne()};
const frage=()=>{k("oeffne",1);k("aendern");k("verz");tipp("2");k("feld","std");tipp("4");k("fragen");return T.querySelector(".frage").innerText.replace(/\\s+/g," ")};
lage("normal");pause();let t=frage();pruefe("Bolus 10:42 über 4 Stunden, Pause ab 12:11","Hinweis: verzögerter Bolus ist abgebrochen",t,/verzögerte Bolus abgebrochen/.test(t));
lage("normal");t=frage();pruefe("Gegenprobe ohne Pause","kein Hinweis",t,!/abgebrochen/.test(t));`);
