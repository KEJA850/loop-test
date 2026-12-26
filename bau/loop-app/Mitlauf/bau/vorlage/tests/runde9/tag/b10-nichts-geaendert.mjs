import { beweis } from './lauf.mjs';
await beweis('„4,0“ nochmal als „4“ getippt: Die App sagt „Geändert.“', `

lage("normal");k("oeffne",1);k("aendern");tipp("4");k("fragen");k("ja");
pruefe("Meldung","Nichts geändert.",S.meldung,S.meldung==="Nichts geändert.");
pruefe("Alte Stände in der Datei","0",E(1).frueher.length,E(1).frueher.length===0);
`);
