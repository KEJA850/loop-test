// Bluetooth ist aus und der letzte Wert war TIEF oder HOCH: ohne „Schau in die Dexcom-App“, die bekommt dann auch nichts (Entscheidung 40, wie T24)
import { beweis } from './gemein.mjs';
await beweis('TIEF und HOCH bei ausgeschaltetem Bluetooth', `
for(const z of ["tief","hoch"])for(const [l,soll] of [["normal",true],["bluetooth",false],["gesperrt",true]])for(const ort of ["heute","sperre"]){
 lage(l);W.zucker={zustand:z,zeit:JETZT-2};S=start({ansicht:ort});zeichne();const t=(ort==="heute"?T.querySelector(".zucker"):T.querySelector(".sperrkarte")).innerText.replace(/\\s+/g," ");
 pruefe(z.toUpperCase()+", "+l+", "+ort,soll?"mit „Schau in die Dexcom-App“":"ohne",t,/Schau in die Dexcom-App/.test(t)===soll&&t.includes(z.toUpperCase()))}
lage("normal");
`);
