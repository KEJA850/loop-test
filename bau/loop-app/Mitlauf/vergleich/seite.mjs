// Prüfung 8, zweiter Teil (T6a, Vertrag 8): würfelt Lagen und schreibt auf, was regeln.js dazu sagt. Danach rechnet der Kern dieselben Lagen (Sources/Vergleich/main.swift).
// Aufruf: node seite.mjs <Ordner bau/seite> <Datei für die Lagen> [Startzahl] [Lagen je Regel]
// Ohne Browser: Gebraucht werden nur Funktionen, die rechnen. Zeiten sind Tausendstelsekunden seit 1970, die Seite bekommt davon die ganze Minute, so wie in nach.js.
import { readFileSync, writeFileSync } from 'node:fs';
import { join } from 'node:path';
import vm from 'node:vm';

const [ordner, ziel, start = '28032027', jeRegel = '1500'] = process.argv.slice(2);
const JETZT = Math.floor(Date.UTC(2027, 1, 3, 11, 0) / 60000);
const TESTBEGINN = JETZT - 20 * 1440;

// ---------- Die Regeln der Seite, mit einer Umwelt, die nur das Nötigste kennt
const umwelt = `
let NULLPUNKT = 0, JETZT = ${JETZT}, TESTBEGINN = ${TESTBEGINN}, ZUCKER = () => null;
let ZONEN = [{ zone: "Europe/Zurich", abstaende: [{ ab: -Infinity, abstand: 60 }] }];
const GENAU = () => JETZT, IST = () => false;`;
const ausgang = `
;globalThis.V = { neuerStand, galt, ende, loestAb, falsch, passtNichtMehr, Z, start, set W(x) { W = x; }, set S(x) { S = x; }, set ZUCKER(f) { ZUCKER = f; },
  inZonen(zonen, jetzt, f) { const davor = [ZONEN, JETZT]; [ZONEN, JETZT] = [zonen, jetzt]; FEST.clear(); try { return f(); } finally { [ZONEN, JETZT] = davor; FEST.clear(); } },
  neueZeit(von, abstand, neu) { if (abstandUm(von) !== abstand) FEST.set(von, abstand); const s = {}; wieDort(s, von, neu); return abstandUm(neu, s); } };`;
const regeln = readFileSync(join(ordner, 'regeln.js'), 'utf8').replace(/\nLOS\(\);\s*$/, '\n');
// Ein Dokument, das alles schluckt. Gezeichnet wird hier nichts
const knoten = () => new Proxy(function () {}, { get: (o, k) => k === Symbol.toPrimitive ? () => '' : k === Symbol.iterator ? function* () {} : o[k] ?? knoten(), set: (o, k, v) => { o[k] = v; return true; }, apply: () => knoten(), construct: () => knoten() });
const welt = vm.createContext({ console, structuredClone, document: knoten(), window: knoten(), matchMedia: knoten(), getComputedStyle: knoten(), ResizeObserver: class { observe() {} }, setTimeout: () => 0, clearTimeout() {}, performance: { now: () => 0 } });
vm.runInContext(umwelt + regeln + ausgang, welt);
const V = welt.V;

// ---------- Würfel, bei gleicher Startzahl immer dieselben
let zustand = +start;
const wurf = () => {
  zustand = (zustand + 0x6D2B79F5) | 0;
  let t = Math.imul(zustand ^ (zustand >>> 15), 1 | zustand);
  t = (t + Math.imul(t ^ (t >>> 7), 61 | t)) ^ t;
  return ((t ^ (t >>> 14)) >>> 0) / 4294967296;
};
const bis = n => Math.floor(wurf() * n);
const eines = l => l[bis(l.length)];
const komma = x => String(x).replace('.', ',');
const minute = ms => Math.floor(ms / 60000);
const ABSTAENDE = [60, 120, -300, 330];

// Zeitzonen rund um die Umstellung am 28.03.2027. Je zwei haben davor denselben Abstand, aber nur eine davon stellt um. Da zeigt sich, ob Seite und Kern dieselbe nehmen
const UMSTELLUNG = Date.UTC(2027, 2, 28, 1, 0) / 60000;
const abstandAm = (zone, t) => {
  const teile = Object.fromEntries(new Intl.DateTimeFormat('en-GB', { timeZone: zone, hourCycle: 'h23', year: 'numeric', month: 'numeric', day: 'numeric', hour: 'numeric', minute: 'numeric' }).formatToParts(t * 60000).map(x => [x.type, +x.value]));
  return Date.UTC(teile.year, teile.month - 1, teile.day, teile.hour, teile.minute) / 60000 - t;
};
const ORTE = ['Europe/Zurich', 'Africa/Algiers', 'Europe/Helsinki', 'Africa/Johannesburg', 'Asia/Kolkata'].map(zone => {
  const [davor, danach] = [UMSTELLUNG - 1, UMSTELLUNG].map(t => abstandAm(zone, t));
  return { zone, abstaende: [{ ab: -Infinity, abstand: davor }, ...(danach === davor ? [] : [{ ab: UMSTELLUNG, abstand: danach }])] };
});

// ---------- Je Regel eine Lage
const LAGEN = {
  // Trägt der Vergleich nach der Änderung noch? Die Uhrzeit liegt oft genau an der Grenze von 15 Minuten, mit Sekunden
  passt() {
    const art = eines(['mahlzeit', 'korrektur']), basis = (JETZT - 200) * 60000;
    const alt = { zeit: basis + bis(60000), dosis: eines([2, 4.05]), gramm: art === 'mahlzeit' ? eines([30, 45]) : null, tempo: eines(['schnell', 'normal', 'langsam']), essen: eines([0, 0, 15, -10]) };
    // Schon einmal verschoben: Es zählt die allererste Uhrzeit
    alt.zuerst = wurf() < .3 ? alt.zeit + eines([-20, -15, -5, 7, 16]) * 60000 : null;
    const neueArt = eines(['mahlzeit', 'mahlzeit', 'korrektur', 'nur_essen']), gleich = wurf() < .6;
    const neu = { art: neueArt, zeit: minute(alt.zuerst ?? alt.zeit) * 60000 + eines([-16, -15, -14, 0, 0, 14, 15, 16]) * 60000 + bis(60000), dosis: neueArt === 'nur_essen' ? null : eines([alt.dosis, 3]), verzoegert: neueArt !== 'nur_essen' && wurf() < .1 };
    neu.gramm = neueArt === 'korrektur' ? null : gleich ? alt.gramm ?? 45 : eines([30, 45]);
    neu.tempo = gleich ? alt.tempo : eines(['schnell', 'normal', 'langsam']);
    neu.essen = neueArt === 'mahlzeit' ? (gleich ? alt.essen : eines([0, 15])) : 0;
    if (art === 'korrektur') alt.essen = 0;
    const e = { zeit: minute(alt.zeit), loopZeit: alt.zuerst == null ? undefined : minute(alt.zuerst), loop: 3, vergleich: 'da', du: alt.dosis, g: alt.gramm ?? undefined, tempo: alt.gramm ? alt.tempo : undefined, essvor: art === 'mahlzeit' ? alt.essen : undefined };
    const s = { art: { mahlzeit: 'Mahlzeit', korrektur: 'Korrektur', nur_essen: 'Nur Essen' }[neueArt], vor: JETZT - minute(neu.zeit), dosis: komma(neu.dosis ?? ''), kh: komma(neu.gramm ?? ''), tempo: neu.tempo, essvor: neu.essen, verz: neu.verzoegert };
    return { alt, neu, soll: !!V.passtNichtMehr(s, e) };
  },
  // Mehrere Änderungen an einem Wert nacheinander, auch Berichtigungen. Danach muss dieselbe Liste dastehen, und an jeder Stelle derselbe Wert gelten
  stand() {
    const alt = [], schritte = [];
    let jetzt = eines([60, 90, 120]);
    const beginn = jetzt, frei = [...Array(9).keys()].map(i => TESTBEGINN + 300 + i * 700);
    for (let i = 0; i < 2 + bis(4); i++) {
      const wert = eines([60, 90, 120]), ab = eines(frei);
      V.neuerStand(alt, jetzt, wert, ab);
      jetzt = wert;
      schritte.push({ wert, ab: ab * 60000 });
    }
    const fragen = [TESTBEGINN, ...frei.flatMap(t => [t - 1, t, t + 1])];
    return { beginn: TESTBEGINN * 60000, wert: beginn, schritte, fragen: fragen.map(t => t * 60000), soll: fragen.map(t => V.galt(alt, jetzt, t)), staende: alt.length + 1 };
  },
  // Pausen und Umstellungen: Wann endet jede wirklich, welche löst eine neue ab, und überschneidet sich die neue mit einer?
  pumpe() {
    const raster = wurf() < .5 ? 10 : 1, zeit = weit => JETZT - raster * bis(Math.floor(weit / raster));
    const liste = [...Array(1 + bis(4)).keys()].map(i => {
      const pause = wurf() < .4, beginn = zeit(400), offen = pause && wurf() < .5, dauer = raster * (1 + bis(Math.floor(240 / raster)));
      return { nr: i + 1, pause, beginn: beginn * 60000, ende: offen ? null : (beginn + dauer) * 60000, selbst: !offen && (pause || wurf() < .3) };
    });
    V.W = { eintraege: liste.map(p => ({ id: p.nr, typ: 'Pumpe', art: p.pause ? 'Pausiert' : 'Weniger', zeit: minute(p.beginn), bis: p.ende == null ? null : minute(p.ende), endeEingabe: p.selbst ? JETZT : null })), umstaende: [], pumpenuhr: { abstand: 60 }, uhrAlt: [], werte: {}, werteAlt: {} };
    const neu = { pause: wurf() < .3, beginn: zeit(400) * 60000, dauer: eines([0.5, 1, 2, 4]) };
    // Oft ganz knapp am Ende einer anderen, dort liegt die Grenze von 4 und 5 Minuten
    const nah = eines(liste);
    if (raster === 1 && nah.ende != null && wurf() < .6) neu.beginn = Math.min(JETZT * 60000, nah.ende - bis(8) * 60000);
    const s = { ...V.start({}), art: 'Pumpe', pumpe: neu.pause ? 'Pausiert' : 'Weniger', rate: '0,5', prozent: false, dauer: komma(neu.dauer), vor: JETZT - minute(neu.beginn) };
    V.S = s;
    const um = minute(neu.beginn), enden = V.enden(liste.length), loest = V.loest(um), satz = V.falsch(s);
    return { liste, neu, soll: { enden, loest, stoert: /^Überschneidet sich/.test(satz), satz: satz.slice(0, 60) }, grob: raster === 10 };
  },
  // Eine Zeit entsteht aus einer anderen (Essen zur Dosis, Ende einer Umstellung): Sie bleibt in deren Zeitzone. Passen zwei zum Abstand, müssen beide dieselbe nehmen
  zone() {
    const zonen = [...ORTE].sort(() => wurf() - .5).slice(0, 2 + bis(3)), jetzt = UMSTELLUNG - 600 + bis(1500), von = Math.min(jetzt - 5, UMSTELLUNG - 400 + bis(500));
    const abstand = abstandAm(eines(zonen).zone, von);
    let dauer = eines([-60, -10, 15, 60, 240, 720]);
    if (von + dauer === jetzt) dauer++;
    return { jetzt: jetzt * 60000, zonen: zonen.map(z => z.zone), von: von * 60000, abstand, dauer, soll: V.inZonen(zonen, jetzt, () => V.neueZeit(von, abstand, von + dauer)) };
  },
  // Fingertest gelöscht: Welche Vergleiche fallen weg? Die Seite schickt genau diese Liste mit, der Kern nimmt sie nur an, wenn er dieselbe hat
  finger() {
    const eintraege = [...Array(1 + bis(5)).keys()].map(i => ({ nr: i + 1, finger: eines([null, 101, 102]), da: wurf() < .7 }));
    V.W = { eintraege: eintraege.map(e => ({ id: e.nr, typ: 'Korrektur', du: 2, zeit: JETZT - e.nr, finger: e.finger ?? undefined, loop: e.da ? 3 : null, vergleich: e.da ? 'da' : 'keiner' })), umstaende: [] };
    return { eintraege, soll: V.fallenWeg(101) };
  }
};
// Kleine Helfer in der Welt der Seite, damit dort nichts doppelt steht. Die Zeile für den Fingertest ist die aus regeln.js („fingertest löschen“) und aus nach.js
vm.runInContext(`
V.enden = n => [...Array(n).keys()].map(i => { const x = ende(W.eintraege.find(e => e.id === i + 1)); return x === Infinity ? null : x * 60000; });
V.loest = t => loestAb(t)?.id ?? null;
V.fallenWeg = id => W.eintraege.filter(x => x.finger === id && hatZahl(x)).map(x => x.id);`, welt);
const filter = 'W.eintraege.filter(x => x.finger === S.id && hatZahl(x))';
if (!readFileSync(join(ordner, 'nach.js'), 'utf8').includes(filter)) throw Error(`nach.js sucht die Vergleiche zum Fingertest nicht mehr mit ${filter}. Dann muss es auch in seite.mjs anders heißen`);

const zeilen = [];
for (const [regel, lage] of Object.entries(LAGEN)) for (let i = 0; i < +jeRegel; i++) zeilen.push({ regel, jetzt: JETZT * 60000, ...lage() });
// „tief“, „hoch“ und „– –“ genau an den Grenzen (F23, T24): Seite und Live-Anzeige müssen dasselbe zeigen
for (const wert of [69, 70, 180, 181]) for (const alter of [14, 15]) {
  V.W = { eintraege: [], umstaende: [] };
  V.ZUCKER = () => ({ zustand: 'wert', wert, pfeil: '→', wort: '', zeit: JETZT - alter });
  const bild = V.Z();
  zeilen.push({ regel: 'anzeige', wert, alter, soll: { zahl: bild.g === String(wert), wort: bild.g === String(wert) ? bild.art : '' } });
}
for (const z of zeilen) if (Array.isArray(z.liste) || z.schritte) z.abstand = eines(ABSTAENDE);
writeFileSync(ziel, zeilen.map(z => JSON.stringify(z)).join('\n') + '\n');
const zahl = r => zeilen.filter(z => z.regel === r).length;
console.log([...Object.keys(LAGEN), 'anzeige'].map(r => `${zahl(r)} ${r}`).join(', ') + ` (Startzahl ${start})`);
