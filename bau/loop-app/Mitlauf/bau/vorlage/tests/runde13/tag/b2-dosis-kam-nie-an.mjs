import { beweis } from './gemein.mjs';
await beweis('Pod war verschlossen: Die Pumpendosis kam nie an, die App behauptet „Da lief sie schon wieder“', `
leer();mahl("45","4",um(11,41));fertig();const id=neuest().id;
const f1=pausiert(um(11,31));
pruefe("Pause ab 11:31 notieren, um 11:41 steht schon eine Pumpendosis","Die Frage nennt die Dosis und den Weg, falls sie nicht ankam",f1,/4,0.IE/.test(f1)&&/Nur Essen/.test(f1));
const f2=wieder(null);
pruefe("Neuer Pod um 12:41, Läuft wieder","Auch der Fall steht da, dass das Insulin nie ankam",f2,/Nur Essen/.test(f2)||!/Da lief sie schon wieder/.test(f2));
oeffne(id);const d=D();
pruefe("Eintrag von 11:41 danach","Hinweis, dass die Pumpe da als pausiert drinsteht",bl(),/Noch offen/.test(bl())&&/Nur Essen/.test(bl()));
erg.push({was:"Datei",erwartet:"(nur zur Ansicht)",geliefert:JSON.stringify([d.pumpe.map(p=>[p.art,p.beginn.slice(11,16),p.ende.slice(11,16)]),d.eintraege.map(e=>[e.zeit.slice(11,16),e.dosis,e.womit])]),gut:true});`);
