// „Pod gewechselt“ beendet an der Pumpe Weniger, Mehr und den verzögerten Bolus, und mit dem neuen Pod läuft sie wieder. Die App ändert nichts von selbst, sie sagt es: im Fenster nach der Notiz, in der Rückfrage, wenn die Notiz schon dasteht, und im Eintrag.
// Was läuft, von 10:31 bis 12:31 (die Pause ist offen). Spalten: wann der Pod gewechselt wurde
import { beweis } from './gemein.mjs';
const TABELLE = `
was läuft        | 10:21   | 10:31   | 10:36 | 11:31 | 12:26 | 12:31   | 12:36
Weniger          | nichts  | nichts  | sagt  | sagt  | sagt  | nichts  | nichts
Mehr             | nichts  | nichts  | sagt  | sagt  | sagt  | nichts  | nichts
100 % weniger    | nichts  | nichts  | sagt  | sagt  | sagt  | nichts  | nichts
verzögert        | nichts  | nichts  | sagt  | sagt  | sagt  | nichts  | nichts
Pause läuft      | nichts  | nichts  | sagt  | sagt  | sagt  | sagt    | sagt
normaler Bolus   | nichts  | nichts  | nichts| nichts| nichts| nichts  | nichts
`.trim().split('\n').map(z => z.split('|').map(x => x.trim())), [kopf, ...zeilen] = TABELLE;
await beweis('Tabelle Pod gewechselt', `
globalThis.MIT_PROZENT=1;const kopf=${JSON.stringify(kopf.slice(1))},zeilen=${JSON.stringify(zeilen)},min=z=>um(...z.split(":").map(Number));
const LAUF={"Weniger":()=>weniger("30","2",um(10,31)),"Mehr":()=>weniger("30","2",um(10,31),{mehr:1}),"100 % weniger":()=>weniger("100","2",um(10,31)),"verzögert":()=>{const f=mahl("60","6",um(10,31),{verz:["3","2"]});fertig();return f},"Pause läuft":()=>pausiert(um(10,31)),"normaler Bolus":()=>{const f=mahl("45","4",um(10,31));fertig();return f}};
const RAT={"verzögert":/Vorzeitig abgebrochen“\\./,"Pause läuft":/„Läuft wieder“\\./},FENSTER={"verzögert":/^Pod gewechselt notiert \\| Damit ist dein verzögerter Bolus von 10:31 abgebrochen\\. Tipp danach in seinem Eintrag auf „Vorzeitig abgebrochen“\\.$/,"Pause läuft":/^Pod gewechselt notiert \\| Deine Pumpe ist seit 10:31 als pausiert notiert\\. Läuft sie jetzt wieder, tipp danach auf der Seite Heute auf „Läuft wieder“\\.$/};
const eintragT=()=>{oeffne(W.eintraege[0].id);return bl()},daten=()=>{const d=datenDatei();return JSON.stringify([d.eintraege,d.pumpe,d.tage,d.werte])},SATZ=z=>new RegExp("Um "+z+" hast du den Pod gewechselt\\\\.");
for(const [was,...soll] of zeilen){const mangel=[],sag=(b,x)=>{if(!b)mangel.push(x)};kopf.forEach((z,i)=>{const ja=soll[i]==="sagt",t=min(z),rat=RAT[was]||/„Vorzeitig beendet“\\./,fen=FENSTER[was]||/^Pod gewechselt notiert \\| Damit ist auch beendet: Basal (30|100) % (weniger|mehr), seit 10:31\\. Tipp dort danach auf „Vorzeitig beendet“\\.$/;
  // zuerst, was läuft, dann der Pod
  lage("normal");leer();LAUF[was]();const vor=daten(),ohne=eintragT();const f=podNotiz(t);sag(ja?fen.test(f):!f,z+" Fenster: "+f);const e=eintragT();sag(ja?SATZ(z).test(e)&&rat.test(e)&&!/nichts mehr zu tun/.test(e):e===ohne,z+" Eintrag: "+e.slice(0,400));sag(daten()===vor,z+" die App hat etwas geändert");
  // Notiz ändern: nur der Text, dann die Uhrzeit weit weg, dann die Art, dann wieder Pod
  notizAuf();schreib("beim Duschen");k("notizok");sag(!S.frage,z+" nur Text geändert, Fenster: "+(S.frage?fr():""));sag(eintragT()===e,z+" nur Text, Eintrag anders");
  notizAuf();k("notizart","sport");k("notizok");let g=S.frage?fr():"";sag(ja?/^Notiz geändert \\| Beim Eintrag von 10:31 \\(.+\\) fällt der Hinweis damit weg\\.$/.test(g)||was==="100 % weniger"&&/^Notiz geändert \\| /.test(g):!g,z+" Pod wird Sport: "+g);if(S.frage)k("ja");sag(eintragT()===ohne,z+" danach Eintrag: "+eintragT().slice(0,300));
  notizAuf();k("notizart","pod");k("notizok");g=S.frage?fr():"";sag(ja?fen.test(g):!g,z+" Sport wird Pod: "+g);if(S.frage)k("ja");sag(eintragT()===e,z+" danach Eintrag");
  // löschen
  notizAuf();k("notizweg");g=fr();sag(/^Notiz löschen\\?/.test(g)&&/Beim Eintrag von 10:31 \\(.+\\) fällt (der|ein) Hinweis damit weg/.test(g)===ja,z+" Löschfrage: "+g);k("ja");sag(eintragT()===ohne,z+" nach dem Löschen: "+eintragT().slice(0,300));sag(daten()===vor,z+" am Ende hat die App etwas geändert");
  // zuerst der Pod, dann was läuft
  leer();const f0=podNotiz(t);sag(!f0,z+" Pod zuerst, Fenster: "+f0);const q=LAUF[was]();sag(ja?SATZ(z).test(q)&&/danach/.test(q)&&rat.test(q):!/den Pod gewechselt/.test(q),z+" Rückfrage danach: "+q);const e2=eintragT();sag(e2===e,z+" andersherum steht im Eintrag etwas anderes: "+e2.slice(0,400));
 });pruefe(was,"in jeder Reihenfolge dasselbe, geändert wird nichts",mangel.length?mangel.length+" falsch: "+mangel.slice(0,4).join(" || ").slice(0,1800):"stimmt",!mangel.length)}
// Und dann eintragen: Die Zeit ist schon vorgewählt, danach ist alles ruhig
for(const [was,knopf] of [["verzögert","abbruch"],["Weniger","laeuft"],["Pause läuft","laeuft"]]){lage("normal");leer();LAUF[was]();podNotiz(um(11,31));const id=W.eintraege[0].id;oeffne(id);if(was==="Pause läuft"){S=start();zeichne();k("laeuft")}else k(knopf,knopf==="laeuft"?id:undefined);const vorgewaehlt=was==="verzögert"?bl().match(/Abgebrochen um (\\S+)/)[1]:uhr(JETZT-S.vor);
 let spaeter="";if(was==="verzögert"){tipp("4,5");k("zeit","abbruch");uhrStellen(um(12,1));k("zeitok");spaeter=bl();k("zeit","abbruch");uhrStellen(um(11,31));k("zeitok");k("abbruchok")}else{uhrStellen(um(12,1));k("zeitok");spaeter=fr();k("nein");uhrStellen(um(11,31));k("zeitok");k("ja")}oeffne(id);const e=bl();
 pruefe(was+", danach eingetragen","11:31 vorgewählt, bei 12:01 ein Hinweis, danach kein Satz mehr zum Pod",vorgewaehlt+" || "+spaeter.slice(0,500)+" || "+e.slice(0,300),vorgewaehlt==="11:31"&&/Um 11:31 hast du den Pod gewechselt\\./.test(spaeter)&&!/den Pod gewechselt\\./.test(e))}
// Mehrere Wechsel und neue Stände: Es zählt der erste Wechsel. Er ist sicher, darum kommt eine neue Basalrate davor oder danach nicht dazu
const basal=(w,t)=>{S=start({ansicht:"einstellungen"});zeichne();k("werteblatt");k("wert","Basalrate");k("feld","1");tipp(w);k("zeit","wert");uhrStellen(t);k("zeitok");k("wertspeichern");const f=fr();k("ja");return f};
leer();LAUF["verzögert"]();podNotiz(um(11,31));let f=podNotiz(um(12,1)),e=eintragT();pruefe("zweiter Wechsel um 12:01","kein Fenster, im Eintrag bleibt 11:31",f+" || "+e.slice(0,400),!f&&/Um 11:31 hast/.test(e)&&!/12:01/.test(e));f=podNotiz(um(11,1));e=eintragT();pruefe("noch ein Wechsel, früher","Fenster, im Eintrag steht 11:01",f+" || "+e.slice(0,400),/abgebrochen/.test(f)&&/Um 11:01 hast/.test(e)&&!/11:31/.test(e));
f=basal("0,9",um(12,6));e=eintragT();pruefe("neue Basalrate nach dem Wechsel","kein Rat dazu",f+" || "+e.slice(0,400),!/verzögerter Bolus/.test(f)&&!/Basalrate/.test(e));f=basal("1",um(10,46));e=eintragT();pruefe("neue Basalrate vor dem Wechsel","kein Rat dazu, im Eintrag steht nur der Wechsel, der ist sicher (seit Runde 18: nie zwei Uhrzeiten)",f+" || "+e.slice(0,600),!/verzögerter Bolus/.test(f)&&!/Basalrate/.test(e)&&/Um 11:01 hast du den Pod gewechselt/.test(e));
// Der erste Wechsel fällt weg, der zweite zählt jetzt
leer();LAUF["verzögert"]();podNotiz(um(11,31));const erste=W.notizen.at(-1).id;podNotiz(um(12,1));S=start({ansicht:"daten"});zeichne();k("notizoeffne",erste);k("notizart","sport");k("notizok");f=S.frage?fr():"";if(S.frage)k("ja");e=eintragT();pruefe("aus dem ersten Wechsel wird Sport, der zweite um 12:01 bleibt","Fenster nennt 12:01 und beginnt nicht mit „Auch“, im Eintrag steht 12:01",f+" || "+e.slice(0,400),/^Notiz geändert \\| Der Eintrag von 10:31 \\(6,0 IE\\) ändert sich dadurch: Um 12:01 hast du den Pod gewechselt\\./.test(f)&&/Um 12:01 hast/.test(e)&&!/11:31/.test(e));
// Der Abbruch ist schon offen: Der geht vor, vorgewählt ist das Frühere
leer();LAUF["verzögert"]();pausiert(um(12,1));f=podNotiz(um(11,31));e=(oeffne(W.eintraege.find(x=>x.verz).id),bl());k("abbruch");pruefe("Pause um 12:01 hat den Bolus abgebrochen, dann Wechsel um 11:31","im Eintrag bleibt es offen, vorgewählt ist 11:31",f+" || "+e.slice(0,400)+" || "+bl().slice(0,200),/Noch offen/.test(e)&&/Abgebrochen um 11:31/.test(bl()));
`);
