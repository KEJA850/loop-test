// Starter: nimmt die vorhandenen Hilfen aus tests/runde7/ablauf/lauf.mjs, dazu ein paar Wege
import { erkunde as e0, beweis as b0 } from '../../runde7/ablauf/lauf.mjs';
const MEHR = `
const vor=m=>{k("zeit","eintrag");while(S.vor<m)k("vor",m-S.vor>=60?"+60":"+5");while(S.vor>m)k("vor",S.vor-m>=60?"-60":"-5");k("zeitok")};
const glatt=t=>t.replace(/<br>/g," / ").replace(/<[^>]*>/g,"");
const mahl=(g,d,min=0,pen)=>{k("eintragen");tipp(g);k("feld","dosis");tipp(d);if(min)vor(min);k("fragen");const f=S.frage;k("ja",pen?"pen":undefined);return f};
const verz=(g,d,sp,std,min=0)=>{k("eintragen");tipp(g);k("feld","dosis");tipp(d);k("verz");tipp(sp);k("feld","std");tipp(std);if(min)vor(min);k("fragen");const f=S.frage.text;k("ja");return f};
const pause=(min=0)=>{k("eintragen");k("art","Pumpe");k("pumpe","Pausiert");if(min)vor(min);if(q("fragen").disabled)return "GESPERRT: "+T.querySelector(".aktion").innerText.replace(/\\s+/g," ");k("fragen");const f=S.frage.text;k("ja");return f};
const basal=(art,rate,dauer,min=0)=>{k("eintragen");k("art","Pumpe");k("pumpe",art);tipp(rate);k("feld","dauer");tipp(dauer);if(min)vor(min);if(q("fragen").disabled)return "GESPERRT: "+T.querySelector(".aktion").innerText.replace(/\\s+/g," ");k("fragen");const f=S.frage.text;k("ja");return f};
const wieder=(min=0)=>{k("laeuft");while(S.vor<min)k("vor",min-S.vor>=60?"+60":"+5");k("zeitok");const f=S.frage.text;k("ja");return f};
const E=i=>datenDatei().eintraege.find(x=>x.id===String(i)),P=()=>datenDatei().pumpe.map(p=>[p.art,p.beginn.slice(5,16),p.ende&&p.ende.slice(5,16),p.geloescht?"geloescht":""].join(" "));
`;
export const erkunde = c => e0(MEHR + c), beweis = (t, c) => b0(t, MEHR + c);
