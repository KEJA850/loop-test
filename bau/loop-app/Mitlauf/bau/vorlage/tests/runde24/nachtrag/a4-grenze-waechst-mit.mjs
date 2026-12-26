// Bleibt „Eintrag ändern“ lange offen, wächst die Grenze nach hinten mit. Sonst liegt die alte Uhrzeit irgendwann davor, und ein Tipp auf „−5“ springt um Stunden nach vorn (Fund t6 Startzahl 51)
import { beweis } from './gemein.mjs';
await beweis('Grenze beim Ändern wächst mit', `
const wahl=()=>T.querySelector(".zeitwahl b").innerText.replace(/\\s+/g," "),bis=()=>bl().match(/Bis [^.]*\\./)?.[0];
const auf=(std,vorher)=>{JETZT=761;LAGE.value="normal";W=welt();S=start({ansicht:"verlauf"});zeichne();k("oeffne",4);k("aendern");if(vorher)k("zeit","eintrag");uhrGeht(JETZT+std*60);zeichne();if(!vorher)k("zeit","eintrag")};
for(const vorher of [false,true]){auf(10,vorher);const a=wahl(),b=bis(),alt=S.vor;k("vor","+5");pruefe((vorher?"Uhrzeitwahl war schon offen":"Blatt war offen")+", 10 Stunden später, 5 Minuten früher","5 Minuten, nicht Stunden. Bis 6 Stunden vor der alten Uhrzeit",[a,wahl(),S.vor-alt,b].join(" | "),S.vor-alt===5&&/6 Stunden vor der alten/.test(b));
 k("zeitzurueck");k("zeit","eintrag");const c=S.vor;k("vor","+60");pruefe("„Abbrechen“, noch einmal, 1 Stunde früher","60 Minuten",S.vor-c,S.vor-c===60)}
// Frisch geöffnet kommt dasselbe heraus
JETZT=761+600;W=welt();S=start({ansicht:"verlauf"});zeichne();k("oeffne",4);k("aendern");k("zeit","eintrag");const frisch=S.max;auf(10,false);pruefe("frisch geöffnet und lange offen","dieselbe Grenze",frisch+" "+S.max,frisch===S.max);
JETZT=761;W=welt();W.notizen=[{id:92,text:"Laufen",zeit:1100-1440,seite:"Heute",zucker:"",neu:true,umstand:93}];W.umstaende=[{id:93,art:"sport",beginn:1100-1440,ende:null,eingabe:1100-1440,geloescht:null}];S=start({ansicht:"daten"});zeichne();k("notizoeffne",92);k("zeit","eintrag");uhrGeht(JETZT+600);zeichne();const n=S.vor;k("vor","+5");pruefe("Notiz, 10 Stunden in der Uhrzeitwahl","5 Minuten",S.vor-n,S.vor-n===5);
// Eine neue Eingabe, die länger als 24 Stunden offen liegt: „früher“ springt nicht nach vorn, „später“ geht
JETZT=761;W=welt();S=start();zeichne();k("eintragen");tipp("45");uhrGeht(JETZT+1500);zeichne();k("zeit","eintrag");const v=S.vor;k("vor","+5");const v1=S.vor;k("vor","-5");pruefe("Mahlzeit, 25 Stunden offen, 5 Minuten früher, dann 5 später","bleibt stehen, dann 5 Minuten später",[v,v1,S.vor].join(),v1===v&&S.vor===v-5);
JETZT=761;
`);
