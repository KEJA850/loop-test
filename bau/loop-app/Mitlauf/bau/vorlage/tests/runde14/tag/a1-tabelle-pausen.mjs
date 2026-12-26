// Die gemeinsame Regel für Dosen und Pausen als Tabelle. Jede Zeile wird durchgeklickt: als Mahlzeit und als Korrektur, zuerst die Dosis und zuerst die Umstellung.
// Die Umstellung beginnt um 10:31. Beendete enden um 11:31, laufende gehen bis nach jetzt (12:41).
//   offen    Frage nennt die Dosis und die Wege. „Noch offen“ im Eintrag mit drei Fällen (kam an, kam nie an, kam vom Pen). Marke auf Heute und im Verlauf. Die nächste Dosis sagt es in der Frage und neben Loops Zahl
//   hinweis  0 IE/h: Ein Bolus kommt da an, außer es war in Wirklichkeit eine Pause. Nur ein Satz in der Frage, egal was zuerst kam, und im Eintrag, nichts Offenes
//   nichts   nirgends ein Wort, im Eintrag steht „nichts mehr zu tun“
//   Pod?     Rückfrage, egal was zuerst kam, und Eintrag sagen, dass die Dosis davor bei einem verstopften Pod vielleicht nicht ganz ankam. Keine Marke, nichts Offenes (seit Runde 15 auch im Eintrag)
import { beweis } from './gemein.mjs';
const TABELLE = `
Dosis um                  | Pause beendet | Pause läuft | 100 % beendet | 100 % läuft | 50 % weniger
06:21 vier Stunden davor  | nichts        | nichts      | nichts        | nichts      | nichts
10:21 davor               | Pod?          | Pod?        | Pod?          | Pod?        | nichts
10:31 gleiche Minute      | Pod?          | Pod?        | Pod?          | Pod?        | nichts
10:33 2 Min. nach Beginn  | offen         | offen       | hinweis       | hinweis     | nichts
11:01 mittendrin          | offen         | offen       | hinweis       | hinweis     | nichts
11:26 5 Min. vor dem Ende | offen         | offen       | hinweis       | hinweis     | nichts
11:27 4 Min. vor dem Ende | nichts        | offen       | nichts        | hinweis     | nichts
11:30 1 Min. vor dem Ende | nichts        | offen       | nichts        | hinweis     | nichts
11:31 genau am Ende       | nichts        | offen       | nichts        | hinweis     | nichts
11:41 danach              | nichts        | offen       | nichts        | hinweis     | nichts
`.trim().split('\n').map(z => z.split('|').map(x => x.trim())), [kopf, ...zeilen] = TABELLE;
await beweis('Tabelle Dosen und Pausen', `
const kopf=${JSON.stringify(kopf.slice(1))},zeilen=${JSON.stringify(zeilen)};globalThis.MIT_PROZENT=1;
const prozent=(p,d)=>{S=start();zeichne();k("eintragen");k("art","Pumpe");k("pumpe","Weniger");tipp(p);k("feld","dauer");tipp(d);zeitSetzen(um(10,31));k("fragen");const f=fr();k("ja");return f};
const stelle={"Pause beendet":()=>{const a=pausiert(um(10,31)),b=wieder(um(11,31));return [a,b]},"Pause läuft":()=>[pausiert(um(10,31))],"100 % beendet":()=>[prozent("100","1")],"100 % läuft":()=>[prozent("100","4")],"50 % weniger":()=>[prozent("50","1")]};
const heute=()=>{S=start();zeichne();return txt().split("Letzte Einträge")[1].split("Nur was du")[0]},verl=()=>{S=start({ansicht:"verlauf"});zeichne();return txt().split("Verlauf Notiz")[1]};
const MARKE=/Dosis in der Pause klären/;
function pruefeFall(u,feld,t,kor,zuerst,pen){const pod=feld==="Pod?",soll=pod?"nichts":feld,f=[],zeit=uhr(t),weg=kor?/Eintrag löschen/:/„Eintrag ändern“ und „Nur Essen“/,sag=(b,x)=>{if(!b)f.push(x)};
 leer();const d=()=>{const f=mahl("45","4",t,{kor,pen});fertig();return f};let fd,fu;if(zuerst==="Dosis"){fd=d();fu=stelle[u]()}else{fu=stelle[u]();fd=d()}
 const e=W.eintraege.find(e=>e.du),id=e.id,laeuft=u==="Pause läuft",nennt=x=>x.includes(zeit+" hast du 4,0");
 if(zuerst==="Dosis")sag(/War der Pod verstopft oder ausgefallen, kam die Dosis von/.test(fu[0])===pod&&(!pod||fu[0].includes(zeit+" (4,0")&&weg.test(fu[0])&&/Plan vom Diabetesteam/.test(fu[0])),"Satz zum Pod: "+fu[0]);
 if(zuerst==="Dosis")fu.forEach((x,i)=>{const muss=soll!=="nichts"||(u==="Pause beendet"&&i===0&&t>um(10,31));sag(nennt(x)===muss&&(!muss||weg.test(x)&&/Kam es nie an/.test(x)&&/vom Pen/.test(x)),"Frage "+(i+1)+" zur Umstellung: "+x)});
 else{const muss=laeuft&&t>=um(10,31)||soll==="offen";sag(/als pausiert (notiert|drin)/.test(fd)===muss,"Frage zur Dosis: "+fd);sag(/War die Pumpe da pausiert, gibt sie auch keinen Bolus ab/.test(fd)===(soll==="hinweis"),"Frage zur Dosis, 0 IE/h: "+fd);sag(/War der Pod verstopft oder ausgefallen, kam diese Dosis/.test(fd)===pod,"Frage zur Dosis, Pod: "+fd)}
 oeffne(id);const b=bl();sag((b.match(/Noch offen/g)||[]).length<2,"doppelt: "+b);if(soll==="offen")sag(/Noch offen/.test(b)&&/Kam das Insulin aus der Pumpe an, (tipp auf der Seite Heute auf „Läuft wieder“|lösch die Pause)/.test(b)&&weg.test(b.split("Eintrag ändern Eintrag löschen")[0])&&/vom Pen/.test(b),"Eintrag: "+b);else sag(!/Noch offen/.test(b)&&(soll==="hinweis"?/steht deine Basalrate auf 0. War die Pumpe da pausiert/.test(b)&&!/nichts mehr zu tun/.test(b):/War der Pod da verstopft/.test(b)===pod&&/nichts mehr zu tun/.test(b)!==pod),"Eintrag: "+b);
 const h=heute(),v=verl();sag(MARKE.test(h)===(soll==="offen"),"Heute: "+h.slice(0,200));sag(MARKE.test(v)===(soll==="offen"),"Verlauf: "+v.slice(0,200));
 const n=mahl("20","2",null),w=bl();fertig();oeffne(neuest().id);const we=bl(),SATZ=new RegExp("Bei der Dosis von "+zeit+" steht deine Pumpe als pausiert drin");
 if(soll==="offen"&&!laeuft)sag(SATZ.test(n)&&/sonst rechnet Loop falsch/.test(n)&&SATZ.test(w)&&SATZ.test(we)&&/Klär das in ihrem Eintrag/.test(we),"nächste Dosis: "+n+" >>> "+w+" >>> "+we);
 else if(laeuft)sag(/seit 10:31 als pausiert notiert/.test(n)&&/Deine Pumpe ist als pausiert notiert/.test(w),"nächste Dosis, Pause läuft: "+n+" >>> "+w);else sag(u==="100 % läuft"?/War die Pumpe da pausiert, gibt sie auch keinen Bolus ab/.test(n)&&!/pausiert/.test(w):!/pausiert/.test(n+w+we),"nächste Dosis: "+n+" >>> "+w);      // läuft 100 % noch, steht die nächste Dosis selbst darin
 return f}
for(const [wann,...soll] of zeilen)kopf.forEach((u,i)=>{const [h,m]=wann.slice(0,5).split(":").map(Number),schlecht=[];let n=0;
 for(const kor of [false,true])for(const zuerst of ["Dosis","Umstellung"]){n++;pruefeFall(u,soll[i],um(h,m),kor,zuerst).forEach(x=>schlecht.push((kor?"Korrektur":"Mahlzeit")+", zuerst "+zuerst+": "+x))}
 pruefe(wann+", "+u,soll[i],n+" Wege, "+(schlecht.length?schlecht.length+" falsch: "+schlecht[0].slice(0,700):"alle richtig"),!schlecht.length)});
// Mit dem Pen gibt es nie einen Widerspruch
const penFalsch=[];for(const u of kopf)for(const [wann] of zeilen){leer();const [h,m]=wann.slice(0,5).split(":").map(Number),fd=mahl("45","4",um(h,m),{pen:1});fertig();const fu=stelle[u](),id=W.eintraege.find(e=>e.du).id;oeffne(id);const b=bl();if(/Noch offen|Basalrate auf 0/.test(b)||MARKE.test(heute()+verl())||fu.some(x=>/hast du 4,0|Pod verstopft/.test(x)))penFalsch.push(u+" "+wann)}
pruefe("Pen oder Spritze, alle Felder","nichts",penFalsch.join(", ")||"nichts",!penFalsch.length);
`);
