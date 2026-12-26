import { beweis } from '../../beweise/lauf.mjs';
await beweis('Pause über mehr als 24 Stunden: Verlauf und Eintrag zeigen nur Uhrzeiten, aus 25 Stunden wird „11:41 bis 12:41“, und beim Ende fehlen die Tagesknöpfe', `
lage("normal");W.eintraege=[{id:50,zeit:701-1440,typ:"Pumpe",art:"Pausiert",text:"",bis:null,eingabe:701-1440}];S=start();zeichne();      // gestern um 11:41 notiert, seither läuft die Uhr weiter
k("laeuft");const knoepfe=[...T.querySelectorAll(".blatt button")].map(b=>b.innerText).join(" ");pruefe("„Läuft wieder seit“, die Pause begann vor 25 Stunden","„−1 Tag“ wie bei der Notiz (T18a: liegt der Beginn mehr als 24 Stunden zurück)",knoepfe,/1 Tag/.test(knoepfe));
k("zeitok");const f=T.querySelector(".frage").innerText.replace(/\\s+/g," ");k("ja");
k("tab","verlauf");const v=T.querySelector('[data-tu=oeffne][data-w="50"]').innerText.replace(/\\s+/g," ");pruefe("Verlauf, die Rückfrage davor sagte: "+f.slice(0,110),"man sieht, dass es heute zu Ende war",v,/heute|gestern/.test(v));
k("oeffne","50");const e=T.querySelector(".rumpf").innerText.replace(/\\s+/g," ");pruefe("Eintrag","man sieht, dass es heute zu Ende war",e.slice(0,120),/bis heute|gestern, 11:41 bis/.test(e));`);
