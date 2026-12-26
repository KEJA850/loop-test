import { beweis } from '../../beweise/lauf.mjs';
await beweis('Fingertest unter 20: Warnung vor Unterzucker verschwindet', `
for(const v of ["27","18","14"]){lage("tief");k("fingertest");tipp(v);const t=T.querySelector(".warn")?.innerText||"keine Warnung";
pruefe("Eingabe "+v+" mg/dL","Das ist tief. Mach zuerst, was in deinem Arztplan steht ...",t,/Das ist tief/.test(t));}
pruefe("14 mg/dL speichern","geht, Loop nimmt 10 bis 600 mg/dL",q("fingerok").disabled?"gesperrt":"frei",!q("fingerok").disabled);`);
