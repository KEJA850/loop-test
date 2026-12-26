// Uhr der Pumpe oder Basalrate umgestellt: Am DASH muss man dafür die Abgabe unterbrechen, das bricht Weniger, Mehr und verzögerten Bolus ab (tech_ch.txt:3944-3945, :4113-4118, :5016, :5041)
import { beweis } from './lauf.mjs';
await beweis('Weniger Basal und verzögerter Bolus laufen, dann stellt sie an der Pumpe die Uhr oder die Basalrate um', `
const B=()=>(T.querySelector(".frage")||T.querySelector(".blatt")||T).innerText.replace(/\\s+/g," ");let gelesen="";const les=()=>gelesen+=" "+B();
const los=()=>{lage("normal");
 // verzögerter Bolus seit 11:41 über 3 Stunden, Weniger seit 11:41 für 4 Stunden
 k("eintragen");tipp("40");k("feld","dosis");tipp("4");k("verz");tipp("2");k("feld","std");tipp("3");k("zeit","eintrag");k("vor","+60");k("zeitok");k("fragen");k("ja");k("fertig");
 k("eintragen");k("art","Pumpe");k("pumpe","Weniger");tipp("0,4");k("feld","dauer");tipp("4");k("zeit","eintrag");k("vor","+60");k("zeitok");k("fragen");k("ja");gelesen="";};
const sagtEs=()=>/abgebrochen|unterbrech|Abbruch noch|Lief dabei/i.test(gelesen);
// A) Uhr an der Pumpe: umgestellt um 12:11
los();k("tab","einstellungen");k("pumpenuhrblatt");les();k("pumpenuhr","ja");les();for(let i=0;i<6;i++)k("vor","+5");les();k("zeitok");les();if(S.frage)k("ja");k("tab","heute");les();
pruefe("Uhr um 12:11 umgestellt: irgendein Satz, dass Weniger und verzögerter Bolus damit abgebrochen sind","ja",sagtEs()?"ja":"nein",sagtEs());
const p=datenDatei().pumpe.at(-1),v=datenDatei().eintraege.at(-1);
pruefe("Uhr: Der Hinweis nennt beide Wege","Vorzeitig beendet und Vorzeitig abgebrochen","Weniger bis "+p.ende.slice(11,16)+", Abbruch "+v.verzoegert.abgebrochen+", Heute "+(/Abbruch noch eintragen/.test(gelesen)?"mit":"ohne")+" Hinweis",/Vorzeitig beendet/.test(gelesen)&&/Vorzeitig abgebrochen/.test(gelesen));
// B) Basalrate: gilt an der Pumpe seit 12:11
los();k("tab","einstellungen");k("werteblatt");les();k("wert","Basalrate");tipp("0,9");les();k("zeit","wert");for(let i=0;i<6;i++)k("vor","+5");k("zeitok");les();k("wertspeichern");les();k("ja");les();k("blattzurueck");k("tab","heute");les();
pruefe("Neue Basalrate ab 12:11: irgendein Satz, dass Weniger und verzögerter Bolus damit abgebrochen sind","ja",sagtEs()?"ja":"nein",sagtEs());
`);
