import { beweis } from './lauf.mjs';
await beweis('tag-3: „Läuft wieder“ vergessen, Dosis aus der Pumpe eingetragen', `
for(const [n,o,v] of [["Dosis vor 20 Minuten",{},20],["verzögerter Bolus vor 5 Minuten",{verz:["2","2"]},5]]){
lage("normal");W.eintraege=[];zeichne();pumpe("Pausiert",60);const f=mahl(45,"4",v,o),b=blattText();
pruefe(n+": Bildschirm nach „Ja, mit der Pumpe“","nicht „nichts mehr zu tun“, denn die Frage verlangte „Läuft wieder“","Frage: "+f.match(/Deine Pumpe ist.*?falsch\\./)[0]+" || danach: "+b.slice(b.indexOf("Gespeichert:")),!/nichts mehr zu tun/.test(b)&&/Läuft wieder/.test(b));
fertig();if(v===20){wieder(25);const e=lesen(e=>e.du);pruefe("nach „Läuft wieder“ mit 12:16","jetzt ist wirklich nichts mehr zu tun",e.slice(-170),/nichts mehr zu tun/.test(e))}}
lage("normal");W.eintraege=[];zeichne();pumpe("Pausiert",60);mahl(45,"4",20,{pen:true});pruefe("Gegenprobe Pen in der Pause","nichts mehr zu tun",blattText().slice(-120),/nichts mehr zu tun/.test(blattText()));
`);
