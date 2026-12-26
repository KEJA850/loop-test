// neuerStand: Falscher Beginn lag vor dem Beginn des Stands davor. Beim Berichtigen kommt der erste Stand nicht zurück
import { beweis } from './lauf.mjs';
await beweis('Maximaler Bolus: 10 seit Testbeginn, 11 seit gestern, 12 mit falschem Tag (vor 3 Tagen), dann auf jetzt berichtigt', `
const setze=(v,tage)=>{k("tab","einstellungen");k("werteblatt");k("wert","Maximaler Bolus");tipp(v);k("zeit","wert");for(let i=0;i<tage;i++)k("vor","+1440");k("zeitok");k("wertspeichern");k("ja");k("blattzurueck")};
setze("11",1);setze("12",3);setze("12",0);
const l=datenDatei().werte.filter(x=>x.name==="Maximaler Bolus"),gilt=t=>l.filter(x=>x.ab<=iso(t)).at(-1).zeilen[0][1];
pruefe("vor 2 Tagen (Wert vom Testbeginn, nie geändert)","10",gilt(JETZT-2880),gilt(JETZT-2880)===10);
pruefe("vor 12 Stunden","11",gilt(JETZT-720),gilt(JETZT-720)===11);
pruefe("jetzt","12",gilt(JETZT),gilt(JETZT)===12);
// Falsche Sorte angetippt, gleich berichtigt, danach noch die Zeit berichtigt: Die nie benutzte Sorte gilt auf einmal
lage("normal");const ins=(n,tage)=>{k("tab","einstellungen");k("insulinblatt");k("insulin",n);for(let i=0;i<3;i++)k("vor","-1440");for(let i=0;i<tage;i++)k("vor","+1440");k("zeitok");k("ja")};
ins("Humalog",1);ins("Fiasp",1);ins("Fiasp",0);
const g=t=>datenDatei().insulin.filter(x=>x.ab<=iso(t)).at(-1).name;
pruefe("Insulin vor 12 Stunden (Humalog war nur vertippt, gewechselt wurde erst heute 12:41)","NovoRapid",g(JETZT-720),g(JETZT-720)==="NovoRapid");
`);
