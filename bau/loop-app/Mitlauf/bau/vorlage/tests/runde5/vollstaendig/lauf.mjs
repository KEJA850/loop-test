// Eigener Starter: nutzt nur die vorhandenen Hilfen, ändert nichts an ihnen
import { readFileSync } from 'node:fs'; import { join, dirname } from 'node:path'; import { fileURLToPath, pathToFileURL } from 'node:url';
const hier = dirname(fileURLToPath(import.meta.url)), b = join(hier, '..', '..', 'beweise');
const { fuehreAus, standard } = await import(pathToFileURL(join(b, 'chrome.mjs')).href);
// alleTexte(): Text von jedem Bildschirm in jeder Situation, dazu jedes Blatt einzeln
const extra = `
const LAGEN=[...LAGE.options].map(o=>o.value);
const nimm=()=>T.innerText.replace(/\\s+/g," ")+" "+[...T.querySelectorAll("[aria-label]")].map(e=>e.getAttribute("aria-label")).join(" ");
const alleTexte=()=>{const r=[];
 for(const [t,s,w] of SPRUNG)for(const l of LAGEN){W=welt({lage:l,...structuredClone(w||{})});if(!(w||{}).lage)W.lage=l;S=kopie(s);zeichne();r.push([t+" / "+l,nimm()])}
 for(const l of LAGEN)for(const a of ["heute","verlauf","daten","einstellungen","home","sperre"]){lage(l);S=start({ansicht:a});zeichne();r.push([a+" / "+l,nimm()])}
 for(let i=1;i<5;i++){lage("normal");S=start({blatt:"einrichten",schritt:i,insulin:"NovoRapid"});zeichne();r.push(["Einrichtung "+i,nimm()])}
 for(const b of ["verbinden","werteblatt","tipps","meldungen","testende","wirkt","aussehen","insulinblatt","finger","favliste"]){lage("normal");S=start({blatt:b,zurueck:null,feld:"finger"});zeichne();r.push(["Blatt "+b,nimm()])}
 for(const e of [0,1,2]){lage("normal");W.ende=e;S=start({ansicht:"daten",blatt:"testende"});zeichne();r.push(["Testende "+e,nimm()])}
 return r};
const suche=re=>alleTexte().filter(([n,t])=>re.test(t)).map(([n,t])=>n);
`;
export async function beweis(titel, code) {
  const { wert, konsole } = await fuehreAus(readFileSync(join(b, 'helfer.js'), 'utf8') + extra + `\nawait (async()=>{${code}})();erg`, process.argv[2] || standard);
  let schlecht = konsole.length; console.log(titel); konsole.forEach(k => console.log('  KONSOLE', k));
  for (const e of wert) { if (!e.gut) schlecht++; console.log(`  ${e.gut ? 'ok    ' : 'FEHLER'} ${e.was}\n         erwartet:  ${e.erwartet}\n         geliefert: ${e.geliefert}`); }
  process.exitCode = schlecht ? 1 : 0;
}
