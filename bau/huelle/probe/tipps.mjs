// Schnell getippte Zahlen mit verschiedenen Ziffern, auch mit zwei Daumen, während die Minute umspringt, neuer Zucker kommt und Antworten zu spät kommen
// Der Klick wird wie am iPhone gezählt: Er gilt der Taste, auf der der Finger aufsetzte. Gibt es die beim Klick nicht mehr, kommt keiner. Chrome selbst ist gnädiger
// Eine andere Seite: APP_SEITE=<Ordner>
import { gruppe, warte } from './huelle.mjs';

const FINGER = `window.d2Finger = { liegt: {}, bis(n) { return Object.entries(this.liegt).filter(([k]) => k !== String(n)).map(([, e]) => e); },
  tu(was, n, w) {
    const beruehrt = (art, e, andere) => { const t = x => new Touch({ identifier: 1, target: x }); e.dispatchEvent(new PointerEvent(art === "touchstart" ? "pointerdown" : "pointerup", { bubbles: true, pointerType: "touch" })); e.dispatchEvent(new TouchEvent(art, { bubbles: true, cancelable: true, touches: andere.map(t), changedTouches: [t(e)] })); };
    if (was === "runter") { const e = [...document.querySelectorAll('[data-tu="taste"]')].find(e => e.dataset.w === w); this.liegt[n] = e; this[n] = e; beruehrt("touchstart", e, Object.values(this.liegt)); }
    if (was === "hoch") { delete this.liegt[n]; beruehrt("touchend", this[n], Object.values(this.liegt)); }
    if (was === "klick" && this[n].isConnected) { for (const art of ["mousedown", "mouseup"]) this[n].dispatchEvent(new MouseEvent(art, { bubbles: true })); this[n].click(); }
  } };`;
// Reihenfolge für zwei Ziffern hintereinander, 0 und 1. Bei drei Ziffern geht es mit 1 und 2 genauso weiter
const ARTEN = {
  'ein Finger': z => z.flatMap((_, i) => [['runter', i], ['hoch', i], ['klick', i]]),
  'ein Finger, das iPhone kommt nicht nach': z => [['runter', 0], ...z.flatMap((_, i) => [['hoch', i], ...(i + 1 < z.length ? [['runter', i + 1]] : []), ['klick', i]])],
  'zwei Daumen': z => [['runter', 0], ...z.flatMap((_, i) => [...(i + 1 < z.length ? [['runter', i + 1]] : []), ['hoch', i], ['klick', i]])],
};
const DOSEN = ['4,5', '0,55', '12', '3,25', '10,5', '0,05', '7,5', '1,05', '11', '20,5'];
const faelle = {};
for (const [art, folge] of Object.entries(ARTEN)) for (const gestoert of [false, true]) faelle[`${art}, ${gestoert ? 'mit' : 'ohne'} Störung`] = async ({ p, oeffne }) => {
  const a = await oeffne();
  await a.k('eintragen');
  if (gestoert) { await a.schritt('stoere', null, '60'); await a.sage('stoere'); }
  await warte(500);
  await a.seite.js(FINGER + '0');
  const falsch = [];
  for (let n = 0; n < 30; n++) {
    // Abwechselnd Gramm (24, 925 …, immer dieselben) und Dosen mit Komma
    const feld = n % 3 === 2 ? 'dosis' : 'kh';
    const zahl = feld === 'dosis' ? DOSEN[(n - 2) / 3] : Array.from({ length: n % 2 ? 3 : 2 }, (_, i) => (n * 7 + i * 3 + 1) % 9 + (i ? 0 : 1)).join('');
    await a.k('feld', feld);
    for (const [was, i] of folge([...zahl])) {
      await a.seite.js(`d2Finger.tu(${JSON.stringify(was)}, ${i}, ${JSON.stringify(zahl[i])})`);
      if (gestoert) await warte((n * 13 + i * 29) % 70);
    }
    const ist = await a.seite.js('S.' + feld);
    const steht = await a.seite.js(`T.querySelector('[data-tu="feld"][data-w="${feld}"] b').innerText.replace(/[^\\d,]/g, "")`);
    if (ist !== zahl || !gestoert && steht !== zahl) falsch.push(`${ist || 'nichts'} statt ${zahl}`);
  }
  p('30 Zahlen, jede stimmt', !falsch.length, `${falsch.length} falsch: ${falsch.slice(0, 8).join(', ')}`);
};
await gruppe('Schnelle Ziffern', faelle);
