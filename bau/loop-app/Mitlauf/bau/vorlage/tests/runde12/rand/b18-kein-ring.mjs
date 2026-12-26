import { beweis } from './lauf.mjs';
await beweis('Kein kleiner Ring mehr: Wie alt der Wert ist, steht in Worten da', `
for(const [l,heute,oben] of [["normal",/vor 2 Min\\., Dexcom G7/,/122.*12:39/],["hoch",/vor 2 Min\\./,/HOCH.*12:39/],["alt",/Letzter Wert 122 vor 23 Min/,/^– –$/],["waermt",/wärmt auf/,/^– –$/]]){lage(l);const h=T.querySelector(".zucker").innerText.replace(/\\s+/g," "),r=T.querySelectorAll(".ring").length;k("raus");const o=T.querySelector(".insel").innerText.replace(/\\s+/g," ").trim(),r2=T.querySelectorAll(".ring").length;k("sperren");const r3=T.querySelectorAll(".ring").length;
pruefe(l,"kein Ring, dafür Worte und oben die Messzeit",h+" | "+o+" | Ringe "+(r+r2+r3),!(r+r2+r3)&&heute.test(h)&&oben.test(o));}`);
