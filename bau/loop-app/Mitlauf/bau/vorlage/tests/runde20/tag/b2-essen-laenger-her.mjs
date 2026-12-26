import { beweis } from '../../beweise/lauf.mjs';
await beweis('Bolus vergessen, gegessen vor 100 Minuten: „Wann isst du?“ bleibt bei „60 Min. vor der Dosis“ stehen, ohne ein Wort, was dann zu tun ist', `
lage("normal");k("eintragen");tipp("60");k("feld","dosis");tipp("6");k("essen");for(let i=0;i<20;i++)k("essvor","-5");
const da=T.querySelector(".zeitwahl b").innerText,blatt_=T.querySelector(".blatt").innerText.replace(/\\s+/g," ");
pruefe("20-mal −5 getippt, also 100 Minuten vor der Dosis","„100 Min. vor der Dosis“ oder ein Satz mit dem Ausweg (Essen als „Nur Essen“ mit seiner Uhrzeit, Dosis als „Korrektur“)",da+" | "+blatt_.slice(0,420),/100 Min/.test(da)||(/Nur Essen/.test(blatt_)&&/Korrektur/.test(blatt_)));
k("essenok");k("fragen");const f=T.querySelector(".frage").innerText.replace(/\\s+/g," ");k("ja");const e=datenDatei().eintraege.at(-1);
if(!/100 Min/.test(da))pruefe("Was danach dasteht (nur zur Ansicht)","-","Rückfrage: "+f+" | Datei: gegessen "+e.essen_zeit.slice(11,16)+", wirklich "+uhr(JETZT-100),true);`);
