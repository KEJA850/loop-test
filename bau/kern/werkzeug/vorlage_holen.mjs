// Klickt sich in der Vorlage durch erfundene Tage und legt ab, was `datenDatei()` dort schreibt. Danach: datendatei.py vorlage <Ordner>
// node vorlage_holen.mjs <Zielordner> [erste Saat] [Anzahl] [Klicks]      am PC mit Node und Chrome, wie mitlauf-design/tests/daten.mjs
import { mkdirSync, readFileSync, writeFileSync } from 'node:fs'; import { join, resolve } from 'node:path';
import { fuehreAus, hier, standard } from '../../../mitlauf-design/tests/beweise/chrome.mjs';
const [ziel, erste = 1, anzahl = 12, klicks = 500] = process.argv.slice(2);
const fuzz = readFileSync(join(hier, 'fuzz.js'), 'utf8').trim().replace(/;$/, '');
mkdirSync(ziel, { recursive: true });
const rest = Array.from({ length: +anzahl }, (_, i) => +erste + i);
await Promise.all(Array.from({ length: 2 }, async () => {
  while (rest.length) {
    const s = rest.shift();
    // `bis` ist das Ende, das im Protokoll steht. Das wirkliche rechnet die Vorlage erst beim Schreiben aus, und der Kern muss auf dasselbe kommen
    // Beim Klicken löst fast nie eine Umstellung die andere ab. Darum kommen hier noch ein paar dazu, dicht beieinander
    const r = await fuehreAus(`window.LAGEN_FEST = true; window.FUZZ = { seed: ${s}, klicks: ${klicks}, profil: '${s % 3 ? '' : 'tief'}' }; ${fuzz};
      { let z = ${s}; const w = n => (z = (z * 48271 + 11) % 2147483647) % n;
        for (let i = 0, zeit = JETZT - 2000 + w(300); i < 9 && zeit < JETZT - 70; i++, zeit += w(4) * 15 + w(3)) {
          const art = ['Pausiert', 'Weniger', 'Mehr'][w(3)], pause = art === 'Pausiert', plan = zeit + 30 * (1 + w(4)), e = { id: ++nr, typ: 'Pumpe', zeit, art, eingabe: Math.min(zeit + w(8), JETZT), bis: pause ? null : plan };
          if (!pause) { if (w(2)) e.rate = 0.05 * (1 + w(20)); else e.prozent = 5 * (1 + w(18)); e.geplant = plan; }
          if (w(3) === 0) { e.bis = zeit + 5 + w(25); e.endeEingabe = Math.min(e.bis + w(9), JETZT); }
          if (w(5) === 0) { e.geloescht = Math.min(e.eingabe + 9, JETZT); W.geloescht.push(e); } else W.eintraege.push(e);
        } }
      ({ datei: datenDatei(), fertig: Object.keys(W.werte).length === 7, pumpe: [...W.eintraege, ...W.geloescht].filter(e => e.typ === 'Pumpe').map(e => ({ id: e.id, ende: e.bis == null ? null : iso(e.bis), ende_eingabe: e.endeEingabe == null ? null : iso(e.endeEingabe) })) })`, resolve(standard));
    if (r.konsole.length) console.log(`Saat ${s}, Konsole: ${r.konsole.join(' ').slice(0, 300)}`);
    if (r.wert.fertig) writeFileSync(join(ziel, `${s}.json`), JSON.stringify(r.wert));
  }
}));
