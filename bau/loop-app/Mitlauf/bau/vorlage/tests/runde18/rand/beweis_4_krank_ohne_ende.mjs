// Der Satz „Der Tag zählt beim Vergleich trotzdem mit“ sieht nur den Tag des Beginns
import { seite, ende } from './gemein.mjs';
const r = await seite(`const satz=()=>[...T.querySelectorAll(".arten ~ p.leise")].map(p=>p.innerText).filter(x=>/Vergleich/.test(x)).join(" ")||"(kein Satz)";
lage("normal");k("notiz");k("notizart","krank");k("zeit","eintrag");for(let i=0;i<24;i++)k("vor","+60");k("zeitok");R.a=satz();k("notizok");k("tab","verlauf");k("besonders","Gestern");k("tab","daten");k("notizoeffne",W.notizen[0].id);R.b=satz();const d=datenDatei();R.datei=JSON.stringify([d.umstaende.map(u=>[u.art,u.beginn.slice(0,16),u.ende]),d.tage]);
lage("leer");k("notiz");k("notizart","krank");R.c=satz();k("notizok");k("tab","verlauf");R.d=!!q("besonders");
lage("normal");k("notiz");k("notizart","sport");k("zeit","eintrag");for(let i=0;i<14;i++)k("vor","+60");k("vor","+5");k("zeitok");k("zeit","notizende");for(let i=0;i<30&&JETZT-S.vor>0;i++)k("vor","+5");while(JETZT-S.vor>0&&S.vor<S.max)k("vor",JETZT-S.vor>=60?"+60":"+5");R.e=satz();`);
ende([['Krank seit gestern, noch kein Ende, gestern schon als besonderer Tag markiert. Heute ist sie noch krank', 'der Satz steht noch da, denn heute zählt voll mit', `${r.b}. In der Datei: ${r.datei}`, r.b !== '(kein Satz)'],
['Erster Tag, noch kein Eintrag, Notiz „Krank“: Der Satz schickt sie zu „Besonderer Tag?“ im Verlauf', 'der Knopf ist dort, oder der Satz fehlt', `Satz: ${r.c} Knopf im Verlauf: ${r.d ? 'ja' : 'nein'}`, r.d || r.c === '(kein Satz)']]);
