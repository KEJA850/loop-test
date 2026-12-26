import { beweis } from './lauf.mjs';
await beweis('Zuerst die Pause notiert, dann den verzögerten Bolus: Dass die Pause ihn abgebrochen hat, sagt die App nur in der anderen Reihenfolge', `
const vor=m=>{k("zeit","eintrag");while(S.vor<m)k("vor",m-S.vor>=60?"+60":"+5");k("zeitok");};
const pause=()=>{k("eintragen");k("art","Pumpe");k("pumpe","Pausiert");vor(30);k("fragen");const f=S.frage.text;k("ja");return f};
const wieder=()=>{k("laeuft");k("vor","+5");k("vor","+5");k("zeitok");k("ja")};
const verz=()=>{k("eintragen");tipp("40");k("feld","dosis");tipp("4");k("verz");tipp("3");k("feld","std");tipp("2");vor(60);k("fragen");const f=S.frage.text;k("ja");k("fertig");return f};
const hat=t=>/abgebrochen/i.test(t),klar=t=>t.replace(/<[^>]*>/g," ");
lage("normal");verz();let f=pause();pruefe("Gegenprobe: erst Bolus 11:41 (3 IE über 2 h), dann Pause ab 12:11","Hinweis: Bolus ist abgebrochen",hat(f)?"Hinweis da":"fehlt",hat(f));
lage("normal");pause();f=verz();pruefe("Erst Pause ab 12:11, dann Bolus 11:41, Pause läuft noch","derselbe Hinweis",klar(f),hat(f));
lage("normal");pause();wieder();f=verz();const e=datenDatei().eintraege.find(x=>x.id===String(W.eintraege[0].id));pruefe("Pause 12:11 bis 12:31, dann Bolus 11:41. In der Datei: "+JSON.stringify(e.verzoegert),"derselbe Hinweis",klar(f),hat(f));`);
