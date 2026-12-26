import { beweis } from './lauf.mjs';
await beweis('Eigene Gegenprobe zu tag-9 und tag-3', `
const g=()=>blattText().match(/(Gegessen|Abgegeben) (Jetzt, )?(gestern, )?\\d\\d:\\d\\d/)?.[0], ew=()=>blattText().match(/Essen wirkt \\w+(, -?\\d+ Min\\. (vor|nach) der Dosis)?/)?.[0];
const neu=()=>{lage("normal");k("eintragen");tipp("45");k("essen");for(let i=0;i<6;i++)k("essvor","-5");k("essenok")};
neu();k("art","Nur Essen");const a=g();k("art","Mahlzeit");pruefe("Mahlzeit, Nur Essen, Mahlzeit","12:11 dann 12:41 und 30 Min. vor",a+" | "+g()+" | "+ew(),/12:11/.test(a)&&/12:41/.test(g())&&/30 Min. vor/.test(ew()));
k("art","Nur Essen");pruefe("nochmal Nur Essen","12:11",g(),/12:11/.test(g()));
k("art","Pumpe");k("art","Nur Essen");pruefe("ueber Pumpe zurueck auf Nur Essen","12:11",g(),/12:11/.test(g()));
k("art","Pumpe");k("art","Mahlzeit");pruefe("ueber Pumpe auf Mahlzeit","12:41, 30 Min. vor",g()+" "+ew(),/12:41/.test(g())&&/30 Min. vor/.test(ew()));
neu();k("art","Pumpe");k("art","Nur Essen");pruefe("Mahlzeit, Pumpe, Nur Essen","12:11",g(),/12:11/.test(g()));
neu();k("art","Nur Essen");k("art","Korrektur");pruefe("Nur Essen, Korrektur","Abgegeben 12:41",g(),/12:41/.test(g()));
lage("normal");k("eintragen");tipp("45");k("art","Nur Essen");pruefe("ohne Essenszeit","jetzt",g(),/12:41/.test(g()));
lage("normal");pause(60);wieder(0);k("eintragen");tipp("45");k("feld","dosis");tipp("4");vor(20);k("fragen");k("ja");k("fertig");
const id=W.eintraege.find(e=>e.du===4&&abs(e)===741)?.id, p=W.eintraege.find(e=>e.art==="Pausiert").id;
k("tab","verlauf");k("oeffne",p);k("loeschen");k("ja");k("tab","heute");pause(60);wieder(36);k("tab","verlauf");k("oeffne",id);
pruefe("Rat befolgt: Pause geloescht, neu 11:41 bis 12:05: "+P().join(" / "),"kein Noch offen mehr",blattText().slice(-200),!/Noch offen/.test(blattText())&&/nichts mehr zu tun|geaendert|Nachgetragen/.test(blattText()));
`);
