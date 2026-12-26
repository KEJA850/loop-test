// Das iPhone steht im Sommer 120 Minuten vor der Weltzeit, nicht 60. „Ja, dieselbe“ heißt dann 120, und die Werte der Pumpe gelten nach dem Unterschied zwischen beiden Uhren
import { beweis } from './gemein.mjs';
await beweis('Uhr an der Pumpe, iPhone auf Sommerzeit', `
const geht=typeof ZONEN!=="undefined";const sommer=()=>{lage("normal");if(geht){stelleAbstand(120);W=welt();S=start();zeichne()}};
const uhrblatt=()=>{S=start({ansicht:"einstellungen"});zeichne();k("pumpenuhrblatt")};
sommer();uhrblatt();k("pumpenuhr","ja");k("zeitok");if(S.frage)k("ja");pruefe("„Ja, dieselbe“","Abstand 120",W.pumpenuhr.abstand,W.pumpenuhr.abstand===120);pruefe("dann kein Hinweis auf verschiedene Uhren","keiner",uhrDiff(JETZT)||"keiner",!uhrDiff(JETZT));
sommer();W.pumpenuhr={gleich:null,seit:null,abstand:120};S=start({blatt:"einrichten",schritt:3,insulin:"Lyumjev"});zeichne();k("pumpenuhrblatt");k("pumpenuhr","ja");pruefe("beim ersten Einrichten im Sommer: „Ja, dieselbe“","Abstand 120, kein Unterschied",W.pumpenuhr.abstand+" "+uhrDiff(JETZT)+" "+S.blatt,W.pumpenuhr.abstand===120&&!uhrDiff(JETZT)&&S.blatt==="einrichten");
sommer();uhrblatt();k("pumpenuhr","nein");k("vor","+60");k("zeitok");k("zeitok");if(S.frage)k("ja");pruefe("die Pumpe zeigt eine Stunde weniger","Abstand 60, „1 Stunde weniger als dein iPhone“",W.pumpenuhr.abstand+" | "+uhrDiff(JETZT),W.pumpenuhr.abstand===60&&/1 Stunde weniger/.test(uhrDiff(JETZT)));
pruefe("Basalrate um 06:30 auf dem iPhone","an der Pumpe ist es 05:30, es gilt noch 0,80",basalUm(um(6,30)),basalUm(um(6,30))===0.8);
const d=datenDatei();pruefe("Datei","Zeiten mit +02:00",d.erstellt,d.erstellt.endsWith("+02:00")&&d.eintraege.every(e=>e.zeit.endsWith("+02:00")));
`);
