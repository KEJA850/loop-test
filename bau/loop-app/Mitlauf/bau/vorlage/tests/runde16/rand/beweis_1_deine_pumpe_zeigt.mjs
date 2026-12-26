// Pumpe umgestellt und eingetragen: Gleich nach „Ja, dieselbe“ behauptet das nächste Blatt „Deine Pumpe zeigt 1 Stunde weniger als dein iPhone.“
// node beweis_1_deine_pumpe_zeigt.mjs [vorlage.html]   Ausgang 1 = Fehler da
import { beweis } from '../../beweise/lauf.mjs';
await beweis('Satz zur Pumpenuhr in den Blättern „Umgestellt um“ und „Seit wann ist das so?“', `
const bl=()=>T.querySelector(".blatt").innerText.replace(/\\s+/g," ").replace("Testmodus, gibt kein Insulin ab ","");
const satz=()=>(bl().match(/Deine Pumpe zeigt .*?iPhone\\.( Hier zählt die Uhrzeit vom iPhone\\.)?/)||["kein Satz"])[0];
const uhr0=()=>{S=start({ansicht:"einstellungen"});zeichne();k("pumpenuhrblatt")};
const anders=st=>{lage("sommer");k("pumpenuhr","nein");for(let i=0;i<st;i++)k("vor","+60");k("zeitok");if(S.frage)k("ja")};
// 1. Zeitumstellung: Pumpe 1 Stunde zurück notiert, später umgestellt und so eingetragen, wie es das Fenster verlangt
anders(1);uhr0();k("pumpenuhr","ja");
pruefe("Eben „Ja, dieselbe“ getippt, Blatt „Umgestellt um“ auf jetzt","nicht das Gegenteil ihrer Antwort",satz(),!/zeigt 1 Stunde weniger/.test(bl()));
// 2. Reise: von 6 auf 3 Stunden umgestellt
anders(6);uhr0();k("pumpenuhr","nein");for(let i=0;i<3;i++)k("vor","-60");k("zeitok");
pruefe("Eben eingestellt: Pumpe zeigt 09:41, iPhone 12:41. Blatt „Seit wann ist das so?“ auf jetzt","3 Stunden oder keine Zahl",satz(),!/zeigt 6 Stunden/.test(bl()));
// 3. Zum ersten Mal anders: Hier fehlt der Satz, obwohl die Uhren jetzt auseinander sind
lage("normal");uhr0();k("pumpenuhr","nein");k("vor","+60");k("zeitok");k("vor","0");
pruefe("Eben eingestellt: Pumpe zeigt 11:41, iPhone 12:41. Blatt „Seit wann ist das so?“ auf jetzt","Hier zählt die Uhrzeit vom iPhone.",satz(),/Uhrzeit vom iPhone/.test(bl()));
// 4. Pumpe geht seit 11:41 wieder gleich, sie trägt etwas von 10:41 nach
lage("normal");W.uhrAlt=[{wert:60,bis:-1440,eingabe:-1440},{wert:0,bis:11*60+41,eingabe:JETZT}];W.pumpenuhr={gleich:true,seit:11*60+41,abstand:60};S=start({ansicht:"einstellungen"});zeichne();const e=txt().match(/Uhr an der Pumpe seit [\\d:]+ (wie am iPhone|andere Zeit)/);
S=start();zeichne();k("eintragen");k("zeit","eintrag");k("vor","+60");k("vor","+60");
pruefe("Einstellungen: "+(e?e[1]:"?")+". Dosis von 10:41 nachtragen","„zeigte da“ oder ähnlich, nicht „zeigt“",satz(),!/Deine Pumpe zeigt 1 Stunde weniger/.test(bl()));
`);
