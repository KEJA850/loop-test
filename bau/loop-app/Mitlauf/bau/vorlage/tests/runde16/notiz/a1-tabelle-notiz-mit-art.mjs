// Jede Art, mit und ohne Text, mit und ohne Ende. Danach geändert, gelöscht, und jedes Mal „Neu seitdem“, die Datendatei, die Notizen-Datei und die Zeile unter „Daten“.
// Daneben läuft eine eigene Liste nach DATENFORMAT.md mit: Ein erstes Ende ergänzt die Zeile, jede andere Änderung setzt bei der alten `geloescht` und legt eine neue an.
import { beweis } from './gemein.mjs';
await beweis('Tabelle Notiz mit Art', `
const NAMEN={sport:"Sport",krank:"Krank",auswaerts:"Auswärts gegessen",periode:"Periode",stress:"Stress",alkohol:"Alkohol",schwer:"Hilfe gebraucht",pod:"Pod gewechselt",eigene:"Eigene"},OHNE=["schwer","pod"];
const zeiten=[um(9,41),um(10,56)],J="2026-12-23T12:41:00"+ZONE,I=m=>new Date(Date.UTC(2026,11,23)+m*60000).toISOString().slice(0,16)+":00"+ZONE;
pruefe("Diese Arten gibt es",Object.values(NAMEN).join(", "),(()=>{lage("normal");S=start();TU.notiz();zeichne();return [...T.querySelectorAll("[data-tu=notizart]")].map(b=>b.innerText).join(", ")})(),[...T.querySelectorAll("[data-tu=notizart]")].map(b=>b.dataset.w+":"+b.innerText).join()===Object.entries(NAMEN).map(x=>x.join(":")).join());
let wege=0;
for(const art of Object.keys(NAMEN)){const mangel=[];
 for(const text of ["","Beim See, <b>4</b> & Wind"])for(const mitE of [false,true]){if(mitE&&OHNE.includes(art)||!text&&art==="eigene")continue;
  for(const danach of ["nichts","text","art","ohneArt","beginn","ende","endeWeg","zweimalEnde","loeschen"]){if(danach.includes("nde")&&OHNE.includes(art))continue;if(danach==="endeWeg"&&!mitE)continue;if(danach==="ohneArt"&&!text)continue;
   wege++;lage("normal");leer();senden();const weg=(text?"mit":"ohne")+" Text, "+(mitE?"mit":"ohne")+" Ende, danach "+danach,sag=(b,x)=>{if(!b)mangel.push(weg+": "+x)};
   sag(seitdem()==="nichts","vorher nicht „nichts“");
   const soll=[];let note={art,text,b:zeiten[0],e:mitE?zeiten[1]:null},alt;
   const neueZeile=()=>soll.push({art:note.art,beginn:I(note.b),ende:note.e==null?null:I(note.e),eingabe:J,geloescht:null});
   const schau=(wo,neu)=>{const d=datenDatei(),ist=d.umstaende.map(({id,...x})=>x),sort=l=>[...l].map(x=>JSON.stringify(x)).sort().join();sag(sort(ist)===sort(soll),wo+" Datendatei: "+JSON.stringify(ist)+" statt "+JSON.stringify(soll));sag(new Set(d.umstaende.map(u=>u.id)).size===d.umstaende.length,wo+" doppelte Kennung");
    if(neu!=null)sag(seitdem()===neu,wo+" Neu seitdem: "+seitdem()+" statt "+neu);
    const l=notizListe();if(!note)sag(!l.length,wo+" steht noch da: "+l);else{const zeit=note.e==null?uhr(note.b):uhr(note.b)+" bis "+uhr(note.e);sag(l.length===1&&(note.art?l[0].startsWith(NAMEN[note.art]+", "+zeit):!Object.values(NAMEN).some(n=>l[0].startsWith(n+","))&&l[0].includes(uhr(note.b)))&&l[0].includes(note.text),wo+" Zeile: "+l)}
    const n=notizDatei(),kopf=note?.text&&n.split("\\n").find(z=>z.startsWith("23.12.2026, "+uhr(note.b)));sag(note?.text?n.includes(note.text)&&/Anzahl: 1\\n/.test(n)&&!!kopf&&(note.art?kopf.endsWith(", Art: "+NAMEN[note.art]):!/Art:/.test(kopf)):/Anzahl: 0\\n/.test(n)&&/Keine Notizen/.test(n)&&!/Art:/.test(n),wo+" Notizen-Datei: "+n.slice(0,300))};
   S=start();zeichne();k("notiz");sag(q("notizok").disabled,"ohne alles speicherbar");k("notizart",art);if(text)schreib(text);zeitBei("eintrag",note.b);sag(OHNE.includes(art)?!q("zeit","notizende"):!!q("zeit","notizende"),"Zeile „Ende eintragen“ falsch");if(mitE)zeitBei("notizende",note.e);sag(!q("notizok").disabled,"nicht speicherbar");k("notizok");sag(!S.frage&&!S.blatt,"Rückfrage: "+S.frage?.titel);neueZeile();schau("neu","1 Notiz");
   if(danach==="nichts"){senden();schau("gesendet","nichts");k("notizoeffne",W.notizen[0].id);k("notizok");schau("nur geöffnet","nichts");continue}
   senden();sag(seitdem()==="nichts","nach dem Senden");k("notizoeffne",W.notizen[0].id);
   if(danach==="loeschen"){k("notizweg");sag(/schon bekommen/.test(S.frage.text)&&/Art und Uhrzeit bleiben in der Datei, als gelöscht markiert/.test(S.frage.text),"Löschfrage: "+S.frage.text);k("ja");soll[0].geloescht=J;note=null;schau("gelöscht","Änderungen");continue}
   if(danach==="text"){note.text="Anders";schreib("Anders")}
   if(danach==="art"){note.art=art==="stress"?"krank":"stress";k("notizart",note.art);soll[0].geloescht=J;neueZeile()}
   if(danach==="ohneArt"){k("notizart",art);note.art=null;note.e=null;soll[0].geloescht=J}
   if(danach==="beginn"){note.b=um(8,41);zeitBei("eintrag",note.b);soll[0].geloescht=J;neueZeile()}
   if(danach==="ende"){const erst=note.e==null;note.e=um(11,41);zeitBei("notizende",note.e);if(erst)soll[0].ende=I(note.e);else{soll[0].geloescht=J;neueZeile()}}
   if(danach==="endeWeg"){k("notizendeweg");note.e=null;soll[0].geloescht=J;neueZeile()}
   if(danach==="zweimalEnde"){const erst=note.e==null;note.e=um(11,1);zeitBei("notizende",note.e);if(erst)soll[0].ende=I(note.e);else{soll[0].geloescht=J;neueZeile()}k("notizok");schau("erstes Mal","1 Notiz");k("notizoeffne",W.notizen[0].id);note.e=um(11,51);zeitBei("notizende",note.e);soll.at(-1).geloescht=J;neueZeile()}
   k("notizok");sag(!S.frage&&!S.blatt,"Rückfrage beim Ändern");schau("geändert","1 Notiz");senden();schau("nochmal gesendet","nichts");
  }}
 pruefe(NAMEN[art],"Datei, Liste, Notizen-Datei und „Neu seitdem“ stimmen",mangel.length?mangel.length+" falsch: "+mangel.slice(0,3).join(" || ").slice(0,1500):"stimmt",!mangel.length)}
pruefe("Wege","über 150",wege,wege>150);
`);
