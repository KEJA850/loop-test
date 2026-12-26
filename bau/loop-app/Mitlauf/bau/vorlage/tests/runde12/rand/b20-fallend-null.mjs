import { beweis } from './lauf.mjs';
await beweis('Fällt der Zucker schnell oder ist er tief, schlägt Loop 0 IE vor, bei ↘ und ↑ nicht', `
for(const [l,null0] of [["sinkt",true],["sinkt3",true],["niedrig",true],["tief",true],["sinkt1",false],["steigt2",false],["ohnepfeil",false]]){lage(l);k("eintragen");tipp("45");k("feld","dosis");tipp("4");k("fragen");k("ja");const e=W.eintraege[0];pruefe(l,null0?"0 IE":"mehr als 0 IE",String(e.loop),null0?e.loop===0:e.loop>0);}`);
