// Neue Basalrate oder umgestellte Pumpenuhr: Dafür verlangt die DASH „Insulinabgabe unterbrechen“ (tech_ch.txt:3898-3901, :4113-4118, :5016, :5041).
// Das bricht Weniger, Mehr und den verzögerten Bolus ab (tech_ch.txt:3944-3945). Wer auf ein anderes Profil umschaltet, muss Weniger und Mehr vorher abbrechen (:3887-3889). Sagt die App das?
// Ein anderes Insulin heißt neuer Pod, auch der bricht beides ab (tech_ch.txt:2396-2398).
// node beweis1_umgestellt.mjs <vorlage.html>   Ausgang 1 = Fehler da, 0 = weg
import { pathToFileURL } from 'node:url'; import { resolve, dirname, join } from 'node:path';
const vorlage = resolve(process.argv[2]), starter = join(process.argv[3] ? resolve(process.argv[3]) : join(dirname(vorlage), 'tests'), 'runde8/tag/lauf.mjs');
const { beweis } = await import(pathToFileURL(starter));
await beweis('Weniger, Mehr oder verzögerter Bolus läuft, dann neue Basalrate oder Uhr an der Pumpe umgestellt', `
const alles=[];const seh=()=>alles.push(txt()+" "+(S.frage?glatt(S.frage.titel+" "+S.frage.text):""));
const rate=()=>{k("tab","einstellungen");k("werteblatt");k("wert","Basalrate");seh();tipp("0,9");k("zeit","wert");while(S.vor)k("vor","-1440");k("zeitok");seh();k("wertspeichern");seh();const f=glatt(S.frage.titel+" "+S.frage.text);k("ja");seh();k("blattzurueck");k("tab","heute");seh();return f};
const uhrUm=()=>{const b=q("pumpenuhr","ja");if(b)k("pumpenuhr","ja");else{k("tab","einstellungen");k("pumpenuhrblatt");seh();k("pumpenuhr","ja")}seh();k("zeitok");seh();if(S.frage)k("ja");k("tab","heute");seh();return "Umgestellt um: Jetzt"};
const sorte=()=>{k("tab","einstellungen");k("insulinblatt");seh();k("insulin","Fiasp");seh();k("zeitok");seh();const f=glatt(S.frage.titel+" "+S.frage.text);k("ja");seh();k("tab","heute");seh();return f};
const sagtEs=()=>alles.some(t=>/(abgebrochen|beendet|endet|abgelöst|Vorzeitig (abgebrochen|beendet)”?“? (tipp|eintr))/i.test(t.replace(/Vorzeitig beendet(?!“)/g,"")));
for(const [n,um,l] of [["neue Basalrate, gilt seit Jetzt",rate,"normal"],["Zeitumstellung: Uhr an der Pumpe umgestellt",uhrUm,"sommer"],["anderes Insulin, also neuer Pod",sorte,"normal"]]){
  lage(l);alles.length=0;basal("Weniger","0,4","4",60);k("tab","heute");alles.length=0;const f=um(),p=datenDatei().pumpe.at(-1);
  pruefe("Weniger 0,40 IE/h seit 11:41 für 4 h, dann "+n+" ("+f.slice(0,90)+")","Hinweis, dass Weniger damit an der Pumpe beendet ist",sagtEs()?"Hinweis kommt":"kein Wort davon, Weniger läuft in der Datei weiter bis "+p.ende.slice(11,16),sagtEs());
  lage(l);const v=verz("60","6","4","4",60);k("fertig");k("tab","heute");alles.length=0;um();const e=W.eintraege.find(x=>x.verz&&x.id>10);k("oeffne",e.id);const t=txt();
  pruefe("6 IE, davon 4 IE über 4 h, seit 11:41, dann "+n,"„Noch offen“ oder „Abbruch noch eintragen“ wie bei einer Pause",(t.match(/Noch offen[^.]*\\.|In dieser App ist nichts mehr zu tun\\./)||["nichts"])[0]+(sagtEs()?"":" Auch sonst kein Hinweis."),sagtEs()||/Noch offen/.test(t));
}
lage("normal");verz("60","6","4","4",60);k("fertig");const g=pause(0);pruefe("Gegenprobe: Pause statt neuer Basalrate","Hinweis kommt",g,/abgebrochen/.test(g));`);
