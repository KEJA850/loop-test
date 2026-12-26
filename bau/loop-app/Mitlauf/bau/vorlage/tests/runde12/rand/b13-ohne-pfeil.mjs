import { beweis } from './lauf.mjs';
await beweis('rand-5: Zahl ohne Pfeil und 62 mg/dL', `
for(const l of ["ohnepfeil","niedrig"]){lage(l);const z1=T.querySelector(".zucker").innerText.replace(/\\s+/g," "),a=T.querySelector(".kurve svg").getAttribute("aria-label");k("raus");const o=T.querySelector(".insel")?.getAttribute("aria-label");k("sperren");const s=T.querySelector(".sperrkarte")?.innerText.replace(/\\s+/g," ")+" / "+T.querySelector(".sperrkarte")?.getAttribute("aria-label");
pruefe(l,"überall Zahl mit mg/dL, nie „Messbereich“",[z1,a.split(". ").pop(),o,s].join(" | "),/mg\\/dL/.test(z1)&&/mg\\/dL/.test(s)&&!/Messbereich/.test(a+o+s))}
`);
