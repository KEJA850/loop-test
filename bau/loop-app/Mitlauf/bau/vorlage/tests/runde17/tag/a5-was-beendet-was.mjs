// Alles, was sie der App angibt, gegen alles, was an der Pumpe gerade laufen kann. Quelle ist das Handbuch: Pause beendet beides (Seite 82), Podwechsel auch (42), ein neuer verzögerter Bolus nur den alten (76), ein normaler Bolus nichts (75), Weniger und Mehr laufen neben dem verzögerten Bolus (77),
// Basalrate bearbeiten und Uhr stellen unterbrechen das Insulin (81, 109), danach läuft die Pumpe wieder. Höchstwerte und Rechenwerte ändern an dem, was läuft, nichts
import { beweis } from './gemein.mjs';
const TABELLE = `
sie gibt an              | Weniger läuft | verzögerter Bolus läuft | Pause läuft
Pumpe pausiert           | endet         | abgebrochen             | endet
Weniger                  | endet         | nichts                  | endet
100 % weniger            | endet         | vielleicht              | endet
neue Basalrate           | vielleicht    | vielleicht              | läuft wieder?
anderes Insulin          | vielleicht    | vielleicht              | läuft wieder?
Uhr an der Pumpe         | vielleicht    | vielleicht              | läuft wieder?
Pod gewechselt           | endet         | abgebrochen             | läuft wieder?
verzögerter Bolus        | nichts        | abgebrochen             | in der Pause
normaler Bolus           | nichts        | nichts                  | in der Pause
Bolus vom Pen            | nichts        | nichts                  | in der Pause
Maximaler Bolus          | nichts        | nichts                  | nichts
Maximale Basalrate       | nichts        | nichts                  | nichts
Kohlenhydrate zu Insulin | nichts        | nichts                  | nichts
Nur Essen                | nichts        | nichts                  | nichts
Fingertest               | nichts        | nichts                  | nichts
Krank                    | nichts        | nichts                  | nichts
Hilfe gebraucht          | nichts        | nichts                  | nichts
`.trim().split('\n').map(z => z.split('|').map(x => x.trim())), [kopf, ...zeilen] = TABELLE;
await beweis('Was beendet was', `
const kopf=${JSON.stringify(kopf.slice(1))},zeilen=${JSON.stringify(zeilen)};globalThis.MIT_PROZENT=1;
const LAUF=[()=>weniger("30","4",um(11,1)),()=>{mahl("60","6",um(11,1),{verz:["3","4"]});fertig()},()=>pausiert(um(11,1))],T1=um(12,1),ein=()=>{S=start({ansicht:"einstellungen"});zeichne()};
const wert=(n,v)=>{ein();k("werteblatt");k("wert",n);k("feld",n==="Basalrate"?"1":"0");tipp(v);k("zeit","wert");uhrStellen(T1);k("zeitok");k("wertspeichern");return fr()},notiz=a=>{S=start();zeichne();k("notiz");k("notizart",a);k("zeit","eintrag");uhrStellen(T1);k("zeitok");k("notizok");return S.frage?fr():""};
const dosis=v=>{S=start();zeichne();k("eintragen");tipp("45");k("feld","dosis");tipp("4");if(v){k("verz");tipp("2");k("feld","std");tipp("1")}zeitSetzen(T1);k("fragen");return fr()},pumpe=(p,r)=>{S=start();zeichne();k("eintragen");k("art","Pumpe");k("pumpe",p);if(r){tipp(r);k("feld","dauer");tipp("1")}zeitSetzen(T1);k("fragen");return fr()};
const TUT={"Pumpe pausiert":()=>pumpe("Pausiert"),"Weniger":()=>pumpe("Weniger","50"),"100 % weniger":()=>pumpe("Weniger","100"),"neue Basalrate":()=>wert("Basalrate","0,9"),"anderes Insulin":()=>{ein();k("insulinblatt");k("insulin","Lyumjev");uhrStellen(T1);k("zeitok");return fr()},"Uhr an der Pumpe":()=>{ein();k("pumpenuhrblatt");k("pumpenuhr","nein");k("vor","+60");k("zeitok");uhrStellen(T1);k("zeitok");return S.frage?fr():""},"Pod gewechselt":()=>notiz("pod"),"verzögerter Bolus":()=>dosis(1),"normaler Bolus":()=>dosis(),"Bolus vom Pen":()=>dosis(),"Maximaler Bolus":()=>wert("Maximaler Bolus","9"),"Maximale Basalrate":()=>wert("Maximale Basalrate","4"),"Kohlenhydrate zu Insulin":()=>wert("Kohlenhydrate zu Insulin","9"),"Nur Essen":()=>{S=start();zeichne();k("eintragen");k("art","Nur Essen");tipp("99");zeitSetzen(T1);k("fragen");return S.frage?fr():""},"Fingertest":()=>{S=start();TU.fingertest();zeichne();tipp("120");k("fingerok");return S.frage?fr():""},"Krank":()=>notiz("krank"),"Hilfe gebraucht":()=>notiz("schwer")};
const SAGT={endet:[/Damit endet: |Damit ist auch beendet: /],abgebrochen:[/Damit ist (auch )?dein verzögerter Bolus von 11:01 abgebrochen/],vielleicht:[/Hast du die Pumpe dafür umgestellt, ist damit auch beendet: |Hast du dafür das Insulin unterbrochen oder den Pod gewechselt, ist dein verzögerter Bolus von 11:01 abgebrochen|War die Pumpe pausiert, ist auch dein verzögerter Bolus von 11:01 abgebrochen/],"läuft wieder?":[/seit 11:01 als pausiert notiert\\. Läuft sie jetzt wieder, tipp danach auf der Seite Heute auf „Läuft wieder“/],"in der Pause":[/seit 11:01 als pausiert notiert\\. Läuft sie schon wieder, tipp zuerst/]},IRGENDWAS=/endet|beendet|abgebrochen|als pausiert notiert/;
for(const [was,...soll] of zeilen)kopf.forEach((lauf,i)=>{lage("normal");leer();LAUF[i]();const t=TUT[was](),ok=soll[i]==="nichts"?!IRGENDWAS.test(t):SAGT[soll[i]][0].test(t);pruefe(was+", "+lauf,soll[i],t||"kein Fenster",ok)});
`);
