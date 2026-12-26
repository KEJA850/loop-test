// Schnell getippte Zahlen mit Komma, auch mit zwei Daumen, während die Minute umspringt, neuer Zucker kommt und Antworten zu spät kommen
// Der Klick wird wie am iPhone gezählt: Er gilt der Taste, auf der der Finger aufsetzte. Gibt es die beim Klick nicht mehr oder hat die Seite ihn abgestellt, kommt keiner
// Wie es das iPhone bei zwei Fingern wirklich macht, weiß Chrome nicht. Darum laufen alle Möglichkeiten: mit Klick, ohne, und zusätzlich zu spät
// Eine andere Seite: APP_SEITE=<Ordner>. Kleines iPhone und große Schrift: FLAECHE=375x667 SCHRIFT=53
import { gruppe, warte } from './huelle.mjs';

const FINGER = `window.d2Finger = { liegt: {}, klickt: {},
  tu(was, n, w, art) {
    const T = document.getElementById("telefon"), alle = () => Object.entries(this.liegt).map(([k, f]) => punkt(+k, f));
    const punkt = (k, f) => new Touch({ identifier: k + 10, target: f.e, clientX: f.x, clientY: f.y });
    // Ist die Taste nicht mehr im Dokument, erfährt es außer ihr niemand, wie am iPhone
    const schicke = (name, f, darf = true) => { f.e.dispatchEvent(new PointerEvent(name === "touchstart" ? "pointerdown" : "pointerup", { bubbles: true, pointerId: n + 10, pointerType: "touch" }));
      return f.e.dispatchEvent(new TouchEvent(name, { bubbles: true, cancelable: darf, touches: alle(), changedTouches: [punkt(n, f)] })); };
    if (was === "runter") { const e = [...T.querySelectorAll('[data-tu="' + (w in { kh: 1, dosis: 1 } ? "feld" : "taste") + '"]')].find(e => e.dataset.w === w); this[n] = null; if (!e) return; const r = e.getBoundingClientRect(); this[n] = this.liegt[n] = { e, x: r.x + r.width / 2, y: r.y + r.height / 2 }; if (art !== "nurKlick") schicke("touchstart", this[n]); }
    if (!this[n]) return;      // Das Komma gibt es nur bei der Dosis
    if (was === "hoch") { delete this.liegt[n]; this.klickt[n] = art === "nurKlick" || schicke("touchend", this[n], art !== "trotzdem"); }
    if (was === "klick" && art !== "nie" && this.klickt[n] && this[n].e.isConnected) { for (const m of ["mousedown", "mouseup"]) this[n].e.dispatchEvent(new MouseEvent(m, { bubbles: true })); this[n].e.click(); }
  } };`;
// Reihenfolge der Finger. Bei drei Ziffern geht es genauso weiter
const nacheinander = z => z.flatMap((_, i) => [['runter', i], ['hoch', i], ['klick', i]]);
const hinterher = z => [['runter', 0], ...z.flatMap((_, i) => [['hoch', i], ...(i + 1 < z.length ? [['runter', i + 1]] : []), ['klick', i]])];
const daumen = z => [['runter', 0], ...z.flatMap((_, i) => [...(i + 1 < z.length ? [['runter', i + 1]] : []), ['hoch', i], ['klick', i]])];
// Alle Klicks erst ganz am Ende
const gesammelt = z => [...daumen(z).filter(([was]) => was !== 'klick'), ...z.map((_, i) => ['klick', i])];
const ARTEN = {
  'ein Finger': [nacheinander],
  'ein Finger, das iPhone kommt nicht nach': [hinterher],
  'zwei Daumen': [daumen],
  'zwei Daumen, das iPhone schickt keinen Klick': [daumen, 'nie'],
  'zwei Daumen, der Klick kommt trotzdem und spät': [gesammelt, 'trotzdem'],
  'ein Finger, der Klick kommt trotzdem': [nacheinander, 'trotzdem'],
  'VoiceOver, nur Klicks': [nacheinander, 'nurKlick'],
  // Der eine Daumen wählt noch das Feld, der andere tippt schon. Landet die Ziffer im Feld davor, ist sie schlimmer als verloren
  'Feld und Ziffern mit zwei Daumen': [daumen, '', true],
  'Feld und Ziffern mit zwei Daumen, das iPhone schickt keinen Klick': [daumen, 'nie', true],
};
const DOSEN = ['4,5', '0,55', '12', '3,25', '10,5', '0,05', '7,5', '1,05', '11', '20,5'];
const flaeche = process.env.FLAECHE?.split('x').map(Number), schrift = process.env.SCHRIFT ? +process.env.SCHRIFT : undefined;
const faelle = {};
for (const [art, [folge, wie = '', mitFeld]] of Object.entries(ARTEN)) for (const gestoert of [false, true]) faelle[`${art}, ${gestoert ? 'mit' : 'ohne'} Störung`] = async ({ p, oeffne }) => {
  const a = await oeffne({ flaeche, schrift });
  await a.k('eintragen');
  if (gestoert) { await a.schritt('stoere', null, '60'); await a.sage('stoere'); }
  await warte(500);
  await a.seite.js(FINGER + '0');
  const falsch = [];
  for (let n = 0; n < 30; n++) {
    // Abwechselnd Gramm (24, 925 …, immer dieselben) und Dosen mit Komma
    const feld = n % 3 === 2 ? 'dosis' : 'kh';
    const zahl = feld === 'dosis' ? DOSEN[(n - 2) / 3] : Array.from({ length: n % 2 ? 3 : 2 }, (_, i) => (n * 7 + i * 3 + 1) % 9 + (i ? 0 : 1)).join('');
    if (!mitFeld) await a.k('feld', feld);
    const andere = feld === 'kh' ? 'dosis' : 'kh', davor = await a.seite.js('S.' + andere), finger = mitFeld ? [feld, ...zahl] : [...zahl];
    for (const [was, i] of folge(finger)) {
      await a.seite.js(`d2Finger.tu(${JSON.stringify(was)}, ${i}, ${JSON.stringify(finger[i])}, ${JSON.stringify(wie)})`);
      if (gestoert) await warte((n * 13 + i * 29) % 70);
    }
    const ist = await a.seite.js('S.' + feld);
    const steht = await a.seite.js(`T.querySelector('[data-tu="feld"][data-w="${feld}"] b').innerText.replace(/[^\\d,]/g, "")`);
    if (ist !== zahl || !gestoert && steht !== zahl) falsch.push(`${ist || 'nichts'} statt ${zahl}`);
    const danach = await a.seite.js('S.' + andere);
    if (danach !== davor) falsch.push(`im falschen Feld ${davor || 'nichts'} -> ${danach}`);
  }
  p('30 Zahlen, jede stimmt', !falsch.length, `${falsch.length} falsch: ${falsch.slice(0, 8).join(', ')}`);
};
await gruppe('Schnelle Ziffern', faelle);
