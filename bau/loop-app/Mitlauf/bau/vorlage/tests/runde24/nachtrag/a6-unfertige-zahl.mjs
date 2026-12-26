// Eine unfertige Zahl („0“, „0,“, „0,0“, „1,“) geht weiter, wenn sie das Feld noch einmal antippt. Nur bei einer fertigen beginnt die nächste Ziffer eine neue. Sonst werden aus gewollten 0,5 IE 5 IE (kontrolle/regel-mengenfeld.md, 16)
import { beweis } from './gemein.mjs';
await beweis('Unfertige Zahl geht weiter', `
globalThis.MIT_PROZENT=1;
const ohne=f=>{lage("normal");f()},fall=(name,auf,feld,lies_)=>{
 const probe=(erst,dann,soll)=>{ohne(auf);if(feld)k("feld",feld);tipp(erst);if(!q("feld",feld))return "kein Feld";k("feld",feld);tipp(dann);return lies_()};
 for(const [erst,dann,soll] of KOMMA[name]||KOMMA.sonst){const ist=probe(erst,dann,soll);pruefe(name+": „"+erst+"“, Feld noch einmal, „"+dann+"“",soll,ist,ist===soll)}
};
// Mit Komma: Dosis, Teil später, Dauer, Rate in IE je Stunde, abgebrochene Menge, Werte aus dem Arztplan
const KOMMA={sonst:[["0,","5","0,5"],["0","5","5"],["0","," ,"0,"],["0,0","5","0,05"],["1,","5","1,5"],["12,","5","12,5"],["4","5","5"],["0,5","2","2"],["1,5","3","3"],["0,00","5","5"],["12","3","3"]],
 // Ganze Zahlen kennen kein Komma. „0“ ist dort genauso unfertig, die nächste Ziffer ersetzt sie wie immer
 "Kohlenhydrate":[["0","5","5"],["45","6","6"]],"Fingertest":[["0","9","9"],["115","8","8"]],"Lieblingsessen":[["0","5","5"],["52","4","4"]],"Prozent":[["0","5","5"],["30","5","5"]],"Korrekturfaktor":[["0","4","4"],["45","5","5"]],
 "Kohlenhydrate zu Insulin":[["0,","5","0,5"],["1,","5","1,5"],["8","9","9"],["10,","5","10,5"]]};
fall("Deine Dosis",()=>k("eintragen"),"dosis",()=>S.dosis);
fall("Kohlenhydrate",()=>k("eintragen"),"kh",()=>S.kh);
fall("Davon später",()=>{dosis("45","6");k("verz")},"spaeter",()=>S.spaeter);
fall("Verteilt über",()=>{dosis("45","6");k("verz")},"std",()=>S.std);
fall("Neue Basalrate",()=>{k("eintragen");k("art","Pumpe");k("pumpe","Weniger");k("prozent")},"rate",()=>S.rate);
fall("Dauer der Umstellung",()=>{k("eintragen");k("art","Pumpe");k("pumpe","Weniger")},"dauer",()=>S.dauer);
fall("Prozent",()=>{k("eintragen");k("art","Pumpe");k("pumpe","Weniger")},"rate",()=>S.rate);
fall("Lieblingsessen",()=>{k("eintragen");k("essen");k("favneu")},"favg",()=>S.favg);
for(const [n,kk] of [["Basalrate","sonst"],["Maximaler Bolus","sonst"],["Maximale Basalrate","sonst"]]){KOMMA[n]=KOMMA.sonst;fall(n,()=>{k("tab","einstellungen");k("werteblatt");k("wert",n)},"0",()=>S.zeilen[0][1])}
for(const n of ["Korrekturfaktor","Kohlenhydrate zu Insulin"])fall(n,()=>{k("tab","einstellungen");k("werteblatt");k("wert",n)},"0",()=>S.zeilen[0][1]);
// Der Fall aus der App: zwischendurch ein anderes Feld, dann zurück
lage("normal");k("eintragen");k("feld","dosis");tipp("0,");k("feld","kh");tipp("45");k("feld","dosis");tipp("5");pruefe("Dosis „0,“, dann 45 g, zurück zur Dosis, „5“","0,5 IE und 45 g",S.dosis+" "+S.kh,S.dosis==="0,5"&&S.kh==="45");
k("fragen");pruefe("Rückfrage","0,5 IE schon abgegeben?",fr(),/^0,5 IE schon abgegeben/.test(fr()));k("nein");
// Uhrzeit dazwischen, „Essen“ dazwischen, Art gewechselt
lage("normal");k("eintragen");tipp("30");k("feld","dosis");tipp("1,");k("zeit","eintrag");k("vor","+5");k("zeitok");tipp("5");pruefe("„1,“, Uhrzeit gewählt, „5“","1,5",S.dosis,S.dosis==="1,5");
lage("normal");k("eintragen");tipp("30");k("feld","dosis");tipp("0,");k("essen");k("essenok");tipp("5");pruefe("„0,“, Blatt „Essen“, „5“","0,5",S.dosis,S.dosis==="0,5");
lage("normal");k("eintragen");k("art","Korrektur");tipp("0,");k("art","Mahlzeit");k("art","Korrektur");tipp("5");pruefe("„0,“, Art gewechselt und zurück, „5“","0,5",S.dosis,S.dosis==="0,5");
// Bolus abgebrochen
lage("normal");k("tab","verlauf");k("oeffne",5);k("abbruch");tipp("0,");k("feld","menge");tipp("5");pruefe("Vorzeitig abgebrochen: „0,“, Feld noch einmal, „5“","0,5",S.menge,S.menge==="0,5");
// Löschen und neu anfangen geht weiter wie bisher
lage("normal");k("eintragen");k("feld","dosis");tipp("0,");k("feld","dosis");k("taste","weg");k("taste","weg");tipp("4");pruefe("„0,“, Feld, zweimal löschen, „4“","4",S.dosis,S.dosis==="4");
`);
