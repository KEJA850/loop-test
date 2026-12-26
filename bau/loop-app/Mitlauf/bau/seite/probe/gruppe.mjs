// Eine Gruppe von Prüfungen mit einem gemeinsamen Chrome. await gruppe('Name', async ({ p, app }) => { … })
import { oeffneApp, starteChrome } from './app.mjs';

export async function gruppe(name, tu) {
  const chrome = await starteChrome(), nur = process.argv.slice(2).find(a => !a.startsWith('--'));
  const offen = [];
  let gut = 0, rot = 0;
  console.log(name);
  const p = (was, erwartet, geliefert, stimmt) => {
    stimmt ? gut++ : rot++;
    if (!stimmt || process.env.ALLES) console.log(`  ${stimmt ? 'ok    ' : 'FEHLER'} ${was}\n         erwartet:  ${erwartet}\n         geliefert: ${typeof geliefert === 'string' ? geliefert : JSON.stringify(geliefert)}`.slice(0, 1500));
  };
  const app = async mehr => { const a = await oeffneApp({ ...mehr, chrome }); offen.push(a); return a; };
  // Jeder Fall für sich: Bricht einer ab, laufen die übrigen trotzdem
  const fall = async (was, f) => {
    if (nur && !was.includes(nur)) return;
    try { await f(); } catch (e) { p(was, 'läuft durch', e.message.slice(0, 700), false); }
    for (const a of offen.splice(0)) {
      const mist = [...a.konsole, ...await a.js('probe.fehler').catch(() => [])];
      if (mist.length) p(was + ', Konsole', 'nichts', mist[0].slice(0, 500), false);
      const stand = pruefeVerlauf(a);
      if (stand) p(was + ', Loops Zahl und Nummern', 'in Ordnung', stand, false);
      const dazu = a.chrome.netz.filter(n => !['index.html', 'seite.css', 'seite.js', 'favicon.ico'].includes(n));
      if (dazu.length) p(was + ', Netz', 'nur die drei Dateien', dazu, false);
      await a.zu();
    }
  };
  await tu({ p, app, fall });
  await chrome.zu();
  console.log(`${gut} bestanden, ${rot} Fehler`);
  process.exitCode = rot ? 1 : 0;
}
// Gilt für jeden Lauf: Kein Stand nennt Loops Zahl, solange er rechnet. Und die Folge der Sicherungen steigt, solange die Seite offen ist. Nach dem Laden zählt sie dort weiter, wo der Kern steht
export const pruefeVerlauf = a => {
  for (const n of a.her) for (const e of n.protokoll?.eintraege ?? []) if (e.vergleich === 'rechnet' && (e.loop || e.ohne_vergleich || e.note)) return `Stand ${n.laufend} nennt schon etwas zu ${e.id}`;
  // Diese drei haben nie eine Antwort. Kommt eine, war die Form falsch
  const falsch = a.her.find(n => n.antwort && ['sichern', 'gezeichnet', 'fehler_melden'].includes(n.antwort.auftrag));
  if (falsch) return `abgelehnt: ${JSON.stringify(falsch.antwort)} ${JSON.stringify(a.hin.find(x => x.nummer === falsch.antwort.nummer)?.inhalt).slice(0, 900)}`;
  let folge = 0;
  for (const x of a.hin) {
    if (x.auftrag === 'laden') folge = 0;
    const f = x.auftrag === 'sichern' ? x.inhalt.folge : x.danach?.folge;
    if (f == null) continue;
    if (f < folge) return `Folge ${f} nach ${folge}`;
    folge = f;
  }
  return null;
};
// Als Text, die Felder nach dem Alphabet. Der Kern aus Swift gibt sie in dieser Reihenfolge zurück, das Modell in der gesendeten
export const fest = x => JSON.stringify(x, (k, v) => v && typeof v === 'object' && !Array.isArray(v) ? Object.fromEntries(Object.entries(v).sort(([a], [b]) => (a < b ? -1 : 1))) : v);
export const GEBUCHT = a => a.filter(x => x.basis != null);
