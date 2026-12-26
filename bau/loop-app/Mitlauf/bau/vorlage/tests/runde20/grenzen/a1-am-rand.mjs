// An jeder Grenze steht, was sie dann tun soll, und einen Schritt davor steht es nicht. Die Tabelle dazu: grenzen.md
import { beweis } from './gemein.mjs';
await beweis('Am Rand', `
globalThis.MIT_PROZENT=1;const neu=l=>{lage(l||"normal");leer();if(l){W.lage=l;W.sensor=true}S=start();zeichne()},B=()=>bl(),mal=(n,...t)=>{for(let i=0;i<n;i++)k(...t)},rand=(was,satz,davor,hin)=>{const v=davor(),h=hin();pruefe(was,"am Rand: "+satz+" | davor: nichts davon",h.slice(0,700),h.includes(satz)&&!v.includes(satz))};
const zeit=(was,auf,stunden,satz)=>{neu(was.startsWith("Fingertest")?"alt":"");auf();k("zeit","eintrag");rand(was,satz,()=>{mal(stunden-1,"vor","+60");mal(11,"vor","+5");return B()},()=>{mal(3,"vor","+5");return B()})};
zeit("Dosis, 24 Stunden",()=>k("eintragen"),24,"Länger her? Dann trag es nicht ein und schreib Kevin eine Notiz.");
zeit("Nur Essen, 24 Stunden",()=>{k("eintragen");k("art","Nur Essen")},24,"Länger her? Dann trag es nicht ein und schreib Kevin eine Notiz.");
zeit("„Weniger“, 24 Stunden",()=>{k("eintragen");k("art","Pumpe");k("pumpe","Weniger")},24,"Länger her? Dann trag es nicht ein und schreib Kevin eine Notiz.");
zeit("Pause, 24 Stunden",()=>{k("eintragen");k("art","Pumpe");k("pumpe","Pausiert")},24,"Länger her? Nimm diese Zeit und schreib Kevin eine Notiz dazu.");
zeit("Notiz, 24 Stunden",()=>{k("notiz");k("notizart","krank")},24,"Länger her? Schreib dazu, wann es war.");
zeit("Fingertest, 6 Stunden",()=>k("fingertest"),6,"Länger her? Dann lass ihn weg, Loop braucht ihn nicht mehr.");
neu();mahl("60","6",JETZT-60);fertig();oeffne(neuest().id);k("aendern");k("zeit","eintrag");rand("Eintrag ändern, 24 Stunden","Länger her? Dann schreib Kevin eine Notiz.",()=>{mal(22,"vor","+60");return B()},()=>{mal(3,"vor","+60");return B()});
const essen=(w,satz)=>{neu();k("eintragen");tipp("60");k("feld","dosis");tipp("6");k("essen");rand("Wann isst du? "+w,satz,()=>{mal(11,"essvor",w);return B()},()=>{mal(4,"essvor",w);return B()})};
essen("-5","Länger her? Dann trag zuerst das Essen als „Nur Essen“ mit seiner Uhrzeit ein und danach die Dosis als „Korrektur“.");essen("5","Erst später gegessen? Dann trag die Dosis als „Korrektur“ ein und das Essen danach als „Nur Essen“ mit seiner Uhrzeit.");
neu();mahl("60","6",um(10,1));fertig();oeffne(neuest().id);k("aendern");k("essen");rand("Wann isst du? beim Ändern","Länger her? Dann geh zurück, tipp oben auf „Korrektur“, speicher das und trag das Essen danach als „Nur Essen“ mit seiner Uhrzeit ein.",()=>{mal(11,"essvor","-5");return B()},()=>{mal(4,"essvor","-5");return B()});
const feld=(was,satz,davor,hin)=>rand(was,satz,()=>{neu();davor();return B()},()=>{neu();hin();return B()});
feld("250 g","Mehr als 250 g nimmt Loop nicht an. Stimmt die Zahl? Dann trag 250 g ein und den Rest danach als „Nur Essen“.",()=>{k("eintragen");tipp("250")},()=>{k("eintragen");tipp("251")});
feld("Mahlzeit ohne Gramm","Nur Insulin? Dann oben „Korrektur“",()=>{k("eintragen");tipp("60")},()=>{k("eintragen");k("feld","dosis");tipp("2")});
feld("Mahlzeit mit 0 IE","Ohne Insulin? Dann oben „Nur Essen“",()=>{k("eintragen");tipp("60")},()=>{k("eintragen");tipp("60");k("feld","dosis");tipp("0")});
const pumpe=(p,d)=>{k("eintragen");k("art","Pumpe");k("pumpe",p[0]);k("feld","rate");tipp(p[1]);k("feld","dauer");tipp(d)};
feld("Pause über 12 Stunden","Mehr als 12 Stunden geht nicht. Pause länger? Trag 12 Stunden ein, danach den Rest ab dort.",()=>pumpe(["Weniger","100"],"12"),()=>pumpe(["Weniger","100"],"13"));
feld("Pause unter einer halben Stunde","War die Pause kürzer? Runde auf und tipp danach im Eintrag auf „Vorzeitig beendet“.",()=>pumpe(["Weniger","100"],"0,5"),()=>pumpe(["Weniger","100"],"0,25"));
feld("„Weniger“ früher beendet","Früher beendet? Nimm die eingestellte Dauer und tipp danach im Eintrag auf „Vorzeitig beendet“.",()=>pumpe(["Weniger","50"],"1"),()=>pumpe(["Weniger","50"],"0,75"));
const wert=(n,z)=>{S=start({ansicht:"einstellungen"});zeichne();k("werteblatt");k("wert",n);k("feld","0");tipp(z)};
feld("Korrekturbereich unter 87","Möglich ist 87 bis 180 mg/dL. Stimmt die Zahl? Steht sie so auf deinem Blatt, sag Kevin Bescheid.",()=>wert("Korrekturbereich","87"),()=>wert("Korrekturbereich","86"));
feld("Sicherheitsgrenze über 110","Möglich ist 67 bis 110 mg/dL. Stimmt die Zahl? Steht sie so auf deinem Blatt, sag Kevin Bescheid.",()=>wert("Sicherheitsgrenze","110"),()=>wert("Sicherheitsgrenze","111"));
neu();k("notiz");const schreib=n=>{const a=T.querySelector("textarea");a.value="x".repeat(n);a.dispatchEvent(new Event("input",{bubbles:true}));return T.querySelector("[data-offen]").innerText+(T.querySelector("[data-tu=notizok]").disabled?" GESPERRT":"")};rand("Notiz voll","Mehr passt nicht hinein. Speicher das und schreib eine zweite Notiz.",()=>schreib(999),()=>schreib(1000));pruefe("Notiz voll","speichern geht weiter",schreib(1000),!/GESPERRT/.test(schreib(1000)));
neu();mahl("","2",um(12,1),{kor:1});fertig();oeffne(neuest().id);k("aendern");let t=B();pruefe("Korrektur ändern, andere Arten grau","ein Satz sagt, was sie tun soll",t,/Gehört Essen dazu\\? Dann lösch den Eintrag und trag ihn als „Mahlzeit“ neu ein\\./.test(t));
`);
