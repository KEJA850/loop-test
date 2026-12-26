import { beweis } from '../../beweise/lauf.mjs';
await beweis('Grenzen der Werte passen nicht zu Loop 3.14.15', `
const probe=(n,v,f="0")=>{lage("normal");k("tab","einstellungen");k("werteblatt");k("wert",n);k("feld",f);tipp(v);k("zeit","wert");k("zeitok");const w=T.querySelector(".aktion .warn")?.innerText||"";return [q("wertspeichern").disabled,w]};
let r=probe("Sicherheitsgrenze","67");pruefe("Sicherheitsgrenze 67 mg/dL","erlaubt, Loop: 66,1 bis 110,9 mg/dL",r[0]?"gesperrt: "+r[1]:"frei",!r[0]);
r=probe("Kohlenhydrate zu Insulin","1,5");pruefe("Kohlenhydrate zu Insulin 1,5 g","gesperrt, Loop: 2 bis 150",r[0]?"gesperrt":"frei",r[0]);
r=probe("Korrekturfaktor","4");pruefe("Korrekturfaktor 4 mg/dL","gesperrt, Loop: 9,1 bis 500,9 mg/dL",r[0]?"gesperrt":"frei",r[0]);`);
