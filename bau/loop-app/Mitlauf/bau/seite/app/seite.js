/* Gebaut aus bau/seite mit bauen.mjs. Nicht hier ändern */
"use strict";
/* Nur in der App, steht vor regeln.js: Macht aus dem Stand vom Kern (bau/bruecke.md, Abschnitt 4) die Welt, mit der die Regeln rechnen.
   Nur hier werden Zeitpunkte in Minuten umgerechnet. Hinüber schickt nur nach.js.
   Beim Laden wird nichts ausgeführt, was die Regeln schon braucht. Los geht es mit LOS(), ganz am Ende von regeln.js. */

// ---------- Uhr ----------
// Zeiten sind Minuten seit 1970. Der Nullpunkt ändert sich also nie, sonst verschöben sich um Mitternacht alle Zeiten
const NULLPUNKT = 0;
// Jetzt mit Sekunden, als Bruchteil einer Minute
const GENAU = () => Date.now() / 60000 - NULLPUNKT;
let JETZT = Math.floor(GENAU());
// Bis der erste Stand da ist, kennt die Seite nur die Zeitzone von JavaScript. Nach einer Reise hängt die vielleicht noch nach
let ZONEN = [{ zone: "", abstaende: [{ ab: -Infinity, abstand: -new Date().getTimezoneOffset() }] }];
let TESTBEGINN = JETZT;
const LERNTBIS = () => TESTBEGINN + 1440;

// "2027-02-03T12:41:33.412+01:00" -> Minuten seit NULLPUNKT, mit Sekunden als Bruchteil
const genaueMinute = text => {
  const ms = Date.parse(text);
  if (!Number.isFinite(ms)) throw Error("Zeitpunkt nicht lesbar");
  return ms / 60000 - NULLPUNKT;
};
const ganzeMinute = text => Math.floor(genaueMinute(text));
// "...+01:00" -> 60
const versatzAus = text => {
  const [, zeichen, h, m] = text.match(/([+-])(\d\d):(\d\d)$/);
  return (zeichen === "-" ? -1 : 1) * (+h * 60 + +m);
};
const zweistellig = n => String(n).padStart(2, "0");
// Minuten seit NULLPUNKT und der Abstand zur Weltzeit -> Zeitpunkt, wie er hinübergeht: drei Nachkommastellen, nie „Z“ (Vertrag 2.1)
const alsZeitpunkt = (t, abstand) => {
  const ms = Math.round((NULLPUNKT + t) * 60000);
  const a = Math.abs(abstand);
  return new Date(ms + abstand * 60000).toISOString().slice(0, 23) + (abstand < 0 ? "-" : "+") + zweistellig(Math.floor(a / 60)) + ":" + zweistellig(a % 60);
};

// ---------- Kennungen und Nummern ----------
// Die Regeln rechnen mit kurzen Zahlen, der Kern mit Kennungen. Eine Zahl bleibt, solange die Seite offen ist, sonst träfe ein Tipp auf ein noch nicht neu gemaltes Bild den falschen Eintrag
const ZAHL_ZU = new Map();
const KENNUNG_ZU = new Map();
const verbinde = (kennung, zahl) => {
  ZAHL_ZU.set(kennung, zahl);
  KENNUNG_ZU.set(zahl, kennung);
};
const zahlVon = kennung => {
  if (!ZAHL_ZU.has(kennung)) verbinde(kennung, ++nr);
  return ZAHL_ZU.get(kennung);
};
const kennungVon = zahl => KENNUNG_ZU.get(zahl) ?? null;
// crypto.randomUUID gibt es bei einer eigenen Adresse vielleicht nicht (Vertrag 2.1)
const neueKennung = () => {
  const b = crypto.getRandomValues(new Uint8Array(16));
  b[6] = b[6] & 15 | 64;
  b[8] = b[8] & 63 | 128;
  const h = [...b].map(x => x.toString(16).padStart(2, "0")).join("").toUpperCase();
  return [h.slice(0, 8), h.slice(8, 12), h.slice(12, 16), h.slice(16, 20), h.slice(20)].join("-");
};

// ---------- Der Stand ----------
let STAND = null;      // der letzte, den die Seite angenommen hat. null: noch keiner, oder sie fängt von vorn an

const alsZonen = zonen => zonen.map(z => ({ zone: z.zone, abstaende: z.abstaende.map(a => ({ ab: ganzeMinute(a.ab), abstand: a.abstand })) }));

// Nur wegen dieser vier Dinge und wegen der Form verwirft die Seite einen Stand (Vertrag 4.3 Nr. 2). null heißt, er passt
const passtNicht = n => {
  if (n.bruecke !== 1 || !["bereit", "einrichtung", "unlesbar"].includes(n.zustand)) return "Form";
  if (n.uhr.heute !== n.uhr.jetzt.slice(0, 10)) return "heute";
  if (abstandIn(alsZonen(n.uhr.zonen)[0], ganzeMinute(n.uhr.jetzt)) !== versatzAus(n.uhr.jetzt)) return "Zeitzone";
  if (new Set(n.uhr.zonen.map(z => z.zone)).size !== n.uhr.zonen.length) return "Zeitzone doppelt";
  const p = n.protokoll;
  if (n.zustand === "bereit" && !p) return "Form";
  if (!p) return null;
  const kennungen = [p.eintraege, p.pumpe, p.fingertests, p.notizen, p.umstaende].flat().map(x => x.id);
  return new Set(kennungen).size === kennungen.length ? null : "Kennung doppelt";
};

// Kleine Widersprüche, die 4.1 ausschließt. Gezeichnet wird trotzdem, der Kern erfährt davon
const widersprueche = n => {
  const l = [];
  const q = n.zucker;
  const spaeter = (text, grenze) => genaueMinute(text) - genaueMinute(n.uhr.jetzt) > grenze;
  if (q?.zeit && spaeter(q.zeit, 1)) l.push("zucker.zeit in der Zukunft");
  if (q?.zustand === "alt" && !q.letzter) l.push("alt ohne letzter");
  if (n.wirkt && (spaeter(n.wirkt.um, 1) || !spaeter(n.wirkt.um, -2.01))) l.push("wirkt.um");
  if (n.wirkt && n.protokoll?.eintraege.some(e => e.vergleich === "rechnet")) l.push("wirkt neben rechnet");
  if (n.protokoll?.eintraege.some(e => e.vergleich === "rechnet" && (e.loop || e.ohne_vergleich || e.note))) l.push("rechnet mit Ergebnis");
  if (n.sensor?.nicht_gefunden && ["wert", "tief", "hoch", "waermt"].includes(q?.zustand)) l.push("nicht_gefunden neben einem Wert");
  if (n.zustand === "bereit" && n.hinweis !== obersteLage(n.lagen)) l.push("hinweis");
  return l;
};

// ---------- Aus dem Protokoll wird W ----------
const zahlText = (name, v) => ["Basalrate", "Maximale Basalrate"].includes(name) ? z(v, 2) : z(v, 0);
const minuteDesTages = text => +text.slice(0, 2) * 60 + +text.slice(3, 5);
// [["06:00", 0.95]] -> [[360, "0,95"]]. Der Korrekturbereich hat in den Regeln zwei Zeilen je Uhrzeit
const zeilenAus = (name, zeilen) => zeilen.flatMap(([um, ...werte]) => werte.map(v => [minuteDesTages(um), zahlText(name, v)]));
// Der Kern sagt „neuer Wert gilt ab“, die Regeln brauchen „alter Wert galt bis“
const fruehere = (staende, wertVon, merke) => staende.slice(0, -1).map((x, i) => {
  const naechster = staende[i + 1];
  return { wert: wertVon(x), bis: merke(naechster.ab), eingabe: ganzeMinute(naechster.eingabe), nur: naechster.nur || undefined };
});

const ART_ZU_TYP = { mahlzeit: "Mahlzeit", korrektur: "Korrektur", nur_essen: "Nur Essen" };
const TYP_ZU_ART = { Mahlzeit: "mahlzeit", Korrektur: "korrektur", "Nur Essen": "nur_essen" };
// Solange Loop rechnet, gibt es nichts von ihm: keine Zahl, keinen Grund, keine Bewertung. Stünde trotzdem etwas im Stand, sieht sie es nicht (Vertrag 4.4)
const nochNichts = { loop: null, ohne_vergleich: null, note: null };
const alsEintrag = (roh, merke, merkeDazu) => {
  const e = roh.vergleich === "rechnet" ? { ...roh, ...nochNichts } : roh;
  const zeit = merke(e.zeit);
  const v = e.verzoegert;
  const x = {
    id: zahlVon(e.id), typ: ART_ZU_TYP[e.art], zeit, eingabe: ganzeMinute(e.eingabe),
    g: e.gramm ?? undefined, du: e.dosis ?? undefined, hypo: e.gegen_unterzucker, tempo: e.tempo ?? undefined, essvor: e.essen_abstand ?? undefined, pen: e.womit === "pen",
    verz: !!v, spaeter: v?.spaeter, std: v?.dauer_h,
    vergleich: e.vergleich ?? undefined, grund: e.ohne_vergleich, note: e.note,
    loop: e.loop?.ie ?? null, gekappt: !!e.loop?.begrenzt, null0: e.loop?.null_grund ?? undefined, finger: e.loop?.fingertest_id ? zahlVon(e.loop.fingertest_id) : undefined,
    loopZeit: ganzeMinute(e.vergleich_zeit), alteStaende: e.alte_staende
  };
  if (v?.abgebrochen) {
    // Aus den Minuten gerechnet, die auf dem Bildschirm stehen. dauer_h rechnet der Kern mit Sekunden, da käme manchmal eine Minute daneben heraus
    x.std = Math.round((merke(v.abgebrochen) - zeit) / 60 * 100) / 100;
    x.abbruch = true;
    x.geplant = [v.geplant.dosis, v.geplant.spaeter, v.geplant.dauer_h];
  }
  // Abgeleitete Zeiten haben die Zeitzone der Zeit, aus der sie kommen (Vertrag 2.1)
  if (x.essvor) merkeDazu(zeit, zeit + x.essvor);
  if (v) merkeDazu(zeit, zeit + Math.round((v.geplant?.dauer_h ?? v.dauer_h) * 60));
  return x;
};
const PUMPENART = { pausiert: "Pausiert", weniger: "Weniger", mehr: "Mehr" };
const alsUmstellung = (p, merke) => ({
  id: zahlVon(p.id), typ: "Pumpe", art: PUMPENART[p.art], zeit: merke(p.beginn), eingabe: ganzeMinute(p.eingabe),
  bis: p.ende == null ? null : merke(p.ende), endeEingabe: p.ende_eingabe == null ? undefined : ganzeMinute(p.ende_eingabe), geplant: p.geplant == null ? undefined : merke(p.geplant),
  rate: p.rate ?? undefined, prozent: p.prozent ?? undefined,
  text: p.prozent != null ? `${p.prozent} % ${p.art}` : p.rate != null ? `${z(p.rate, 2)} IE/h` : ""
});
const alsFingertest = (f, merke) => ({ id: zahlVon(f.id), typ: "Zucker", wert: f.wert, zeit: merke(f.zeit), eingabe: ganzeMinute(f.eingabe) });

// Gibt W und die Zeiten mit fremdem Abstand zurück. An der Seite ändert sich dabei noch nichts: Lässt sich etwas nicht lesen, gilt der alte Stand weiter
const welt = (n, zonen) => {
  const fest = new Map();
  const jetzige = t => abstandIn(zonen[0], t);
  const merke = text => {
    const t = ganzeMinute(text);
    if (versatzAus(text) !== jetzige(t)) fest.set(t, versatzAus(text));
    return t;
  };
  const merkeDazu = (von, t) => {
    const abstand = fest.get(von);
    if (abstand == null) return;
    const zone = zonen.find(x => abstandIn(x, von) === abstand);
    const dort = zone ? abstandIn(zone, t) : abstand;
    if (dort !== jetzige(t)) fest.set(t, dort);
  };
  const p = n.protokoll ?? { eintraege: [], pumpe: [], fingertests: [], werte: [], insulin: [], pumpenuhr: [], umstaende: [], notizen: [], tage: [] };
  // In der Reihenfolge des Eintragens, bei genau gleicher Eingabe Einträge vor Pumpe vor Fingertests (Vertrag 4.3).
  // In jeder Liste bleibt die Reihenfolge, wie sie ist, auch wenn die Uhr am iPhone dazwischen zurückgestellt wurde. Danach richtet sich auch der Kern
  const inFolge = (liste, mache) => {
    let zuletzt = -Infinity;
    return liste.map(x => {
      zuletzt = Math.max(zuletzt, Date.parse(x.eingabe));
      return { um: zuletzt, x, mache };
    });
  };
  const alle = [...inFolge(p.eintraege, alsEintrag), ...inFolge(p.pumpe, alsUmstellung), ...inFolge(p.fingertests, alsFingertest)]
    .sort((a, b) => a.um - b.um)
    .map(({ x, mache }) => mache(x, merke, merkeDazu));
  const namen = Object.keys(WDEF);
  const staendeVon = Object.fromEntries(namen.map(name => [name, p.werte.filter(w => w.name === name)]));
  const einrichten = n.einrichtung;
  const uhren = p.pumpenuhr;
  const letzteUhr = uhren.at(-1);
  const pumpeAbstand = einrichten ? einrichten.pumpenuhr?.abstand : letzteUhr?.abstand;
  return {
    fest,
    W: {
      eintraege: alle.reverse(), geloescht: [], offen: null,
      besonders: Object.fromEntries(p.tage.map(tag => [tag, true])),
      sensor: !!n.sensor?.verbunden, suche: !!n.sensor?.suche,
      insulin: einrichten ? einrichten.insulin ?? "" : p.insulin.at(-1)?.name ?? "",
      insulinAlt: fruehere(p.insulin, x => x.name, merke),
      werte: einrichten
        ? Object.fromEntries(einrichten.werte.map(w => [w.name, zeilenAus(w.name, w.zeilen)]))
        : Object.fromEntries(namen.filter(name => staendeVon[name].length).map(name => [name, zeilenAus(name, staendeVon[name].at(-1).zeilen)])),
      werteAlt: Object.fromEntries(namen.filter(name => staendeVon[name].length > 1).map(name => [name, fruehere(staendeVon[name], x => zeilenAus(name, x.zeilen), merke)])),
      pumpenuhr: { gleich: pumpeAbstand == null ? null : pumpeAbstand === jetzige(JETZT), seit: uhren.length > 1 ? merke(letzteUhr.ab) : null, abstand: pumpeAbstand ?? jetzige(JETZT) },
      uhrAlt: fruehere(uhren, x => x.abstand, merke),
      umstaende: p.umstaende.map(u => ({ id: zahlVon(u.id), art: u.art, beginn: merke(u.beginn), ende: u.ende == null ? null : merke(u.ende), eingabe: ganzeMinute(u.eingabe), geloescht: null })),
      notizen: p.notizen.map(x => ({ id: zahlVon(x.id), text: x.text, zeit: merke(x.zeit), seite: x.seite, zucker: x.zucker, umstand: x.umstand == null ? null : zahlVon(x.umstand), neu: x.gesendet !== "ja", gesendet: x.gesendet === "fruehere_fassung" })),
      artenWeg: [...n.eigenes?.arten_weg ?? []],
      fav: (n.eigenes?.lieblingsessen ?? []).map(f => ({ id: zahlVon(f.id), n: f.name, g: f.gramm, t: f.tempo })),
      geteilt: n.daten?.zuletzt_gesendet == null ? null : merke(n.daten.zuletzt_gesendet),
      ende: n.daten?.test_ende ?? 0
    }
  };
};

// ---------- Was die Regeln von außen fragen (umwelt.md) ----------
const IST = lage => lage === "unlesbar" ? STAND.zustand === "unlesbar" : STAND.lagen.includes(lage);
// Der wichtigste zuerst, Tabelle in T23. Welcher oben steht, sagt der Kern. Nur wenn seine Antwort nicht zu den Lagen passt, zählt diese Liste
const RANG = ["bluetooth_aus", "bluetooth_verboten", "uhr_falsch", "aenderung_fehlt", "uhr_neu", "laeuft_bald_ab", "zucker_steigt", "senden", "update", "mitteilungen_aus"];
const obersteLage = lagen => RANG.find(l => lagen.includes(l)) ?? null;
const HINWEIS = () => STAND.hinweis && STAND.lagen.includes(STAND.hinweis) ? STAND.hinweis : obersteLage(STAND.lagen);
const ERLEDIGT = () => {};      // sagt der nächste Stand
const ANGABE = () => ({ fassung: STAND.app.fassung, ablauf: Date.parse(STAND.app.laeuft_ab) / 864e5, tage: STAND.daten?.tage_im_test ?? 1, zuckerwerte: STAND.daten?.zuckerwerte ?? 0 });

const ZUCKER = () => {
  const q = STAND.zucker;
  if (!q) return { zustand: "kein_sensor" };
  const erster = STAND.sensor.erster_wert_gegen;
  return {
    zustand: q.zustand, wert: q.wert, pfeil: q.pfeil ?? "", wort: q.wort ?? "",
    zeit: q.zeit == null ? null : ganzeMinute(q.zeit),
    // TIEF und HOCH hat der Sensor nie als Zahl gemessen, darum steht dort auch keine
    letzter: q.letzter && { wert: q.letzter.art === "wert" ? q.letzter.wert : q.letzter.art.toUpperCase(), zeit: ganzeMinute(q.letzter.zeit) },
    erster: erster == null ? null : ganzeMinute(erster)
  };
};
const KURVE = () => (STAND.kurve ?? []).map(([um, v]) => [ganzeMinute(um), v]);
// Älter als 2 Minuten oder aus der Zukunft: Dann steht „–“ da (Vertrag 4.3). Ebenso, solange Loop noch für eine Dosis rechnet
const WIRKT = () => {
  const w = STAND.wirkt;
  if (!w || W.eintraege.some(rechnet)) return null;
  const alter = GENAU() - genaueMinute(w.um);
  return alter > 2 || alter < -1 ? null : { insulin: w.insulin, essen: w.essen, insulin_kurve: w.insulin_kurve, essen_kurve: w.essen_kurve };
};
const NEUSEITDEM = () => STAND.daten?.neu_seitdem ?? { alles: true, eintraege: 0, notizen: 0, sonst: false };
const TESTENDE = () => W.ende;

let A = { design: "klar", modus: "auto", bild: null, aussen: true };
const ANZIEHEN = () => kleide();      // auch wenn das iPhone selbst zwischen hell und dunkel wechselt. Dann geht nichts hinüber (Vertrag 3.6)
const uebernimmAussehen = eigenes => {
  if (!eigenes || JSON.stringify(eigenes.aussehen) === JSON.stringify(A)) return;
  A = { ...eigenes.aussehen };
  kleide();
};

// Das malt oder macht in der App iOS
const STATUS = () => `<div class="status"></div>`;
const STRICH = () => "";
const AUSSEN = () => "";
const TEILMENUE = () => ["", "", ""];

// Das macht der Kern
const RECHNE = () => {};
const MERKALT = () => {};

// Diese vier gehen als Auftrag hinüber, bevor die Regeln sie rufen (nach.js)
const SUCHEN = () => {};
const VORBEREITEN = () => {};
const IPHONE = () => {};
const BILDWAHL = () => {};

// Knöpfe, Sichern und Lebenszeichen führt nach.js aus. Es steht hinter den Regeln, darum hier nur der Weg dorthin
const FUEHRE = (tu, w) => fuehreAus(tu, w);
const GETIPPT = () => sichere();
const GEZEICHNET = () => meldeGezeichnet();
// Erst wenn alles gelesen ist, auch nach.js
const LOS = () => setTimeout(() => beginne(), 0);
"use strict";
/* Die Regeln und Bildschirme von Loop Test. Diese eine Datei läuft am PC (Vorlage) und in der App.
   Nichts hier ist gespielt: keine feste Uhrzeit, kein fester Tag, keine erfundenen Werte. bau/seite/pruefen.mjs bricht ab, wenn sich so etwas einschleicht.
   Was GROSS geschrieben ist und hier nicht erklärt wird, kommt von außen: am PC aus gespielt.js, in der App aus vor.js und nach.js. Die Liste mit Erklärung steht in umwelt.md.
   Zeiten sind Minuten seit NULLPUNKT, immer ganze Minuten. Nur S.um trägt Sekunden. */
const z = (n, s = 1) => n.toLocaleString("de-DE", { minimumFractionDigits: s, maximumFractionDigits: 2 });
const lies = t => parseFloat((t || "0").replace(",", ".")) || 0;
const I = {
  heute: '<path d="M3 13.5l4.2-4.6 3.6 4 4.4-6.4L21 12"/>', verlauf: '<path d="M4 6.5h16M4 12h16M4 17.5h10"/>', daten: '<path d="M12 15V4m0 0L8 8m4-4l4 4M5 13v6h14v-6"/>',
  einstellungen: '<path d="M10.1 5.2L10.4 2.5L13.6 2.5L13.9 5.2L15.5 5.8L17.5 4.2L19.8 6.5L18.2 8.5L18.8 10.1L21.5 10.4L21.5 13.6L18.8 13.9L18.2 15.5L19.8 17.5L17.5 19.8L15.5 18.2L13.9 18.8L13.6 21.5L10.4 21.5L10.1 18.8L8.5 18.2L6.5 19.8L4.2 17.5L5.8 15.5L5.2 13.9L2.5 13.6L2.5 10.4L5.2 10.1L5.8 8.5L4.2 6.5L6.5 4.2L8.5 5.8z"/><circle cx="12" cy="12" r="2.9"/>', plus: '<path d="M12 5v14M5 12h14"/>',
  info: '<circle cx="12" cy="12" r="9"/><path d="M12 11v5.5M12 7.6v.2"/>', zurueck: '<path d="M9 6l-6 6 6 6h12V6zM12.5 9.5l5 5m0-5l-5 5"/>',
  sensor: '<rect x="5" y="7" width="14" height="10" rx="5"/><path d="M12 12h.01"/>', pumpe: '<rect x="4.5" y="6" width="15" height="12" rx="3.5"/><path d="M9 10h6"/>', haken: '<path d="M5 12.5l4.5 4.5L19 7.5"/>',
  luft: '<circle cx="12" cy="12" r="2"/><path d="M8 16a5.7 5.7 0 010-8m8 0a5.7 5.7 0 010 8M5 19a10 10 0 010-14m14 0a10 10 0 010 14"/>', blase: '<path d="M4 5h16v11h-9l-5 4v-4H4z"/>', ordner: '<path d="M3 6h7l2 2.5h9V19H3z"/>',
  person: '<circle cx="12" cy="8" r="3.6"/><path d="M5 20a7 7 0 0114 0"/>', foto: '<rect x="3" y="5" width="18" height="14" rx="3"/><circle cx="8.500" cy="10" r="1.600"/><path d="M4 17.500l5-4 3.500 2.500 4-4.500 4 4"/>', stift: '<path d="M4 20l1-4L16 5l3 3L8 19z"/>'
};
const icon = (n, g = 24) => `<svg width="${g}" height="${g}" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true">${I[n]}</svg>`;

// Jede Zeit ist ein Zeitpunkt: Minuten seit NULLPUNKT, einem festen Augenblick. Um Mitternacht, auf Reisen und bei der Zeitumstellung ändert sich daran nichts
// Uhrzeit und Tag entstehen erst beim Anzeigen, mit dem Abstand zur Weltzeit, den das iPhone damals hatte (ZONEN). Gespeichert wird nie ein Tagesname und nie „Minuten seit heute“
const rund = m => ((m % 1440) + 1440) % 1440;
const uhrzeit = m => { m = rund(m); return `${String(Math.floor(m / 60)).padStart(2, "0")}:${String(m % 60).padStart(2, "0")}`; };      // Minute eines Tages, zum Beispiel aus dem Programm der Pumpe
// Eine Zeit behält den Abstand, den sie beim Eintragen hatte, auch nach einer Reise (Vertrag 2.1). Wo er anders ist als der jetzige, steht er in FEST (gespeichert) oder in S.fest (im offenen Blatt)
const FEST = new Map();
const eigener = (t, s = S) => s?.fest?.[t] ?? FEST.get(t);
const abstandIn = (zone, t) => (zone.abstaende.findLast(a => a.ab <= t) || zone.abstaende[0]).abstand;
const abstandUm = (t, s = S) => eigener(t, s) ?? abstandIn(ZONEN[0], t);
// Was weder aus einem Eintrag noch aus dem Blatt kommt, hat immer die jetzige Zeitzone: heute, die Stunden unter der Kurve, der erste Wert vom Sensor (Vertrag 4.3).
// Sonst zählte dort der Abstand eines Eintrags, der zufällig in derselben Minute liegt
const hier = t => abstandIn(ZONEN[0], t);
const uhrHier = t => uhrzeit(NULLPUNKT + t + hier(t));
const tagHeute = () => Math.floor((NULLPUNKT + JETZT + hier(JETZT)) / 1440);
// Welche Zeitzone hat eine Zeit, die schon dasteht? Die erste der Liste, deren Abstand zu ihr passt. Passt keine, gilt ihr Abstand auch für die Zeiten daneben
const zoneVon = (t, s) => {
  const abstand = eigener(t, s);
  if (abstand == null) return ZONEN[0];
  return ZONEN.find(z => abstandIn(z, t) === abstand) || { abstaende: [{ ab: -Infinity, abstand }] };
};
// `neu` entsteht aus `von`: verstellt, Beginn plus Dauer, Essen zur Dosis. Es bekommt dieselbe Zeitzone, mit deren Abstand zu dieser Zeit (Vertrag 4.1)
// Eingetragen wird er auch dann, wenn zufällig ein anderer Eintrag mit fremder Zeitzone in derselben Minute liegt. „Jetzt“ hat immer die jetzige
const wieDort = (s, von, neu) => {
  const abstand = abstandIn(zoneVon(von, s), neu);
  if (neu !== JETZT && abstand !== abstandUm(neu, s)) s.fest = { ...s.fest, [neu]: abstand };
  return neu;
};
const ortszeit = t => NULLPUNKT + t + abstandUm(t);
const tagNr = t => Math.floor(ortszeit(t) / 1440);      // Tage seit 1970 nach der Uhr des iPhones
const uhr = t => uhrzeit(ortszeit(t));
const datum = (n, wie) => new Date(n * 864e5).toLocaleDateString("de-DE", { ...wie, timeZone: "UTC" }), datumLang = n => datum(n, { day: "numeric", month: "long" }), datumKurz = n => datum(n, { day: "numeric", month: "numeric" }), datumVoll = n => datum(n, { day: "numeric", month: "numeric", year: "numeric" });
const tagTitel = n => ["Heute", "Gestern", "Vorgestern"][tagHeute() - n] || datumLang(n);
const tagSchluessel = n => new Date(n * 864e5).toISOString().slice(0, 10);      // 2026-12-23
let nr = 10;
// Deine Werte: [Uhrzeit in Minuten, Zahl]. Namen wie in den Menüs der Pumpe.
const WDEF = {
  "Basalrate": { e: "IE/h", art: "zeiten", c: "gleich wie an der Pumpe", stand: [[0, "0,80"], [360, "0,95"]] },
  "Kohlenhydrate zu Insulin": { e: "g", art: "zeiten", c: "1 IE reicht für", stand: [[0, "10"]] },
  "Korrekturfaktor": { e: "mg/dL", art: "zeiten", c: "1 IE senkt um", stand: [[0, "45"]] },
  "Korrekturbereich": { nurLoop: true, e: "mg/dL", art: "bereich", c: "vom Diabetesteam, an der Pumpe nur ähnlich als Ziel-BZ", stand: [[0, "100"], [0, "110"]] },
  "Sicherheitsgrenze": { nurLoop: true, e: "mg/dL", art: "einfach", c: "vom Diabetesteam, gibt es an der Pumpe nicht", stand: [[0, "80"]] },
  "Maximaler Bolus": { e: "IE", art: "einfach", c: "gleich wie an der Pumpe", stand: [[0, "10"]] },
  "Maximale Basalrate": { e: "IE/h", art: "einfach", c: "gleich wie an der Pumpe", stand: [[0, "3,00"]] }
};
const start = m => ({ ansicht: "heute", blatt: null, art: "Mahlzeit", feld: "kh", frisch: true, kh: "", dosis: "", rate: "", dauer: "", spaeter: "", std: "", prozent: false, vor: 0, vmin: 0, max: 360, verz: false, hypo: false, tempo: "normal", essvor: 0, finger: "", favg: "", favname: "", notiztext: "", notizalt: "", notizid: null, notizart: null, notizende: null, pumpe: null, frage: null, meldung: "", offen: false, id: null, aendern: null, schritt: 1, insulin: null, zurueck: null, ...m });
// Kurze Sperren zählen mit performance.now(). Die Uhrzeit kann zurückspringen, dann wären die Knöpfe eine Stunde lang taub
let W = null, S = null, sperrBis = 0;      // W: was gespeichert ist, S: was gerade offen ist. Beides setzt LOS()
const ablauf = () => datum(ANGABE().ablauf, { day: "numeric", month: "long", year: "numeric" });
const DESIGNS = { klar: "Klar", zitrone: "Zitrone", tagebuch: "Tagebuch", kontrast: "Kontrast" };
const nacht = matchMedia("(prefers-color-scheme: dark)");
const istDunkel = () => A.modus === "dunkel" || (A.modus === "auto" && nacht.matches);

const test = `<div class="test" role="note">${icon("info", 20)}<span><b>Testmodus</b>, gibt kein Insulin ab</span></div>`;
const eintrag = id => W.eintraege.find(e => e.id === id);
const abs = e => e.zeit;
// Vergangenes am Tag nach heute gibt es nach einer Reise nach Westen, dann mit Datum
const tagVon = t => { const n = tagNr(t) - tagHeute(); return n > 0 && t <= JETZT ? datumLang(tagNr(t)) + ", " : n >= 0 ? "" : n === -1 ? "gestern, " : n === -2 ? "vorgestern, " : datumLang(tagNr(t)) + ", "; };      // ab dem dritten Tag das Datum, das findet sie im Kalender
const zeitVon = m => tagVon(m) + uhr(m);
const umVon = m => tagVon(m).replace(", ", " ").replace(/^(?=\d)/, "am ") + "um " + uhr(m), UmVon = m => umVon(m).replace(/^./, c => c.toUpperCase());      // „um 12:41“ oder „gestern um 21:41“
const vonZeit = m => (/^\d+\. /.test(tagVon(m)) ? "vom " : "von ") + zeitVon(m);      // „von gestern, 21:41“ oder „vom 20. Dezember, 21:41“
const undListe = l => l.length < 2 ? l.join("") : l.slice(0, -1).join(", ") + " und " + l.at(-1);
const vonBis = (a, b) => `${zeitVon(a)} bis ${tagVon(a) === tagVon(b) ? uhr(b) : tagVon(b) ? zeitVon(b) : "heute, " + uhr(b)}`;
const zeitText = v => v === 0 ? `Jetzt, ${uhr(JETZT)}` : zeitVon(JETZT - v);
const galt = (alt, jetzt, t) => [...(alt || []).map((a, i) => ({ wert: a.wert, ab: i ? alt[i - 1].bis : -Infinity })), { wert: jetzt, ab: alt?.length ? alt.at(-1).bis : -Infinity }].reverse().find(x => x.ab <= t).wert;      // was zur Zeit t galt, der zuletzt eingetragene Stand gewinnt
const pumpenMin = t => rund(NULLPUNKT + t + galt(W.uhrAlt, W.pumpenuhr.abstand, t));      // Minute des Tages nach der Uhr der Pumpe
// Minuten, die eine Uhr vor der anderen geht. Ganze Tage zählen nicht, denn die Pumpe kennt nur die Uhrzeit (Vertrag 2.5). −720 bis 719
const uhrzeitDiff = (a, b) => rund(a - b + 720) - 720;
const pumpeGleich = () => W.pumpenuhr.gleich == null ? null : !uhrzeitDiff(W.pumpenuhr.abstand, hier(JETZT));      // zeigt sie gerade dasselbe wie das iPhone? null: noch nie gefragt
const jetztWert = n => { const w = W.werte[n]; return w ? lies([...w].reverse().find(x => x[0] <= pumpenMin(JETZT))[1]) : 0; };
const wertUm = (n, t) => lies([...galt(W.werteAlt[n], W.werte[n], t)].reverse().find(x => x[0] <= pumpenMin(t))[1]);
const basalUm = t => wertUm("Basalrate", t);      // normale Rate zur Uhrzeit t
const istBereich = n => WDEF[n].art === "bereich";      // zwei Zeilen je Uhrzeit: von und bis
const schnell = n => ["Fiasp", "Lyumjev"].includes(n);      // nur diese zwei rechnet Loop anders, InsulinModelProvider.swift:19-29
const paare = zl => zl.filter((x, i) => i % 2 === 0).map((x, i) => [x, zl[i * 2 + 1]]);
const maxBolus = () => jetztWert("Maximaler Bolus") || 10;
// Ein Durchgang geht alle Einträge des ganzen Tests durch, ohne etwas zu ändern. Umstellungen, ihr Ende, der Auslöser je verzögertem Bolus und die Pause je Dosis werden darin nur einmal gerechnet und danach vergessen, sonst dauert eine Rückfrage nach 90 Tagen Sekunden. Außerhalb rechnet alles jedes Mal neu
let MERK = null;
const durchgang = f => { const davor = MERK; MERK = {}; try { return f(); } finally { MERK = davor; } };
const einmal = (was, e, f) => { if (!MERK) return f(); const m = MERK[was] ||= new Map(); if (!m.has(e)) m.set(e, f()); return m.get(e); };
const pumpen = () => einmal("pumpen", 0, () => W.eintraege.filter(e => e.typ === "Pumpe").sort((a, b) => abs(b) - abs(a) || b.id - a.id));
const ende = e => einmal("ende", e, () => { const l = pumpen(), n = l[l.indexOf(e) - 1]; return Math.min(e.bis ?? Infinity, n ? abs(n) : Infinity); });
const laufend = () => pumpen().find(e => ende(e) > JETZT);
// Löscht sie eine Umstellung, gilt die davor wieder bis zu ihrem Ende oder bis zur nächsten
const giltDannWieder = e => { const l = pumpen(), i = l.indexOf(e), v = l[i + 1], n = l[i - 1], bis = v ? Math.min(v.bis ?? Infinity, n ? abs(n) : Infinity) : 0; if (!v || bis <= abs(e)) return ""; const pause = v.art === "Pausiert", dosen = an => inPauseDosen(abs(v), bis, an, x => !pausenfehler(x)), wer = pause ? `Die Pause ${vonZeit(abs(v))}` : `Das „${v.art}“ ${vonZeit(abs(v))}`;
  const pod = neuerPod(abs(v), bis); if (pod != null) return `<br><b>${wer} gilt dann wieder.</b> ${UmVon(pod)} hast du den Pod gewechselt${pause ? `. ${v.bis == null && bis === Infinity ? LAEUFT("danach ") : `Lief die Pumpe da schon wieder, ${neuMit(v)}`}` : `, damit war es schon zu Ende. ${v.endeEingabe == null && v.bis - bis <= FAST ? "Tipp danach in seinem Eintrag auf „Vorzeitig beendet“." : neuMit(v).replace(/^./, c => c.toUpperCase())}`}${nennt("zeit", v)}${nennt("neuerpod", v)}${pause ? dosen("stimmen die Zeiten der Pause dann nicht.") : ""}`;
  return nennt("zeit", v) + (bis > JETZT ? `<br><b>${wer} läuft dann weiter${bis < Infinity ? " bis " + uhr(bis) : ""}.</b>${pause ? " Läuft deine Pumpe wieder, tipp danach auf „Läuft wieder“." + dosen("lief die Pumpe da schon wieder.") : ""}` : `<br><b>${wer} gilt dann bis ${zeitVon(bis)}.</b>${pause ? dosen("stimmen die Zeiten der Pause dann nicht.") : ""}`); };
const endeFalsch = e => ` Stimmt das Ende? Wenn nicht, ${neuGeht(e) ? "lösch diese Umstellung im Verlauf und trag sie mit dem richtigen Ende neu ein." : ZU_ALT}`;
// Pumpe und iPhone zeigen verschiedene Zeiten: An jeder Stelle steht, welche zählt. Gerechnet mit der gewählten Zeit, denn vor der Umstellung zeigten beide vielleicht dasselbe
const uhrDiff = t => { const d = uhrzeitDiff(galt(W.uhrAlt, W.pumpenuhr.abstand, t), abstandUm(t)), h = Math.floor(Math.abs(d) / 60), m = Math.abs(d) % 60; return Math.abs(d) < 15 ? "" : `Deine Pumpe ${d === uhrzeitDiff(W.pumpenuhr.abstand, hier(JETZT)) ? "zeigt" : "zeigte da"} ${[h ? h + (h > 1 ? " Stunden" : " Stunde") : "", m ? m + " Minuten" : ""].filter(Boolean).join(" ")} ${d < 0 ? "weniger" : "mehr"} als dein iPhone.`; };
const uhrAnders = t => uhrDiff(t) && uhrDiff(t) + " Hier zählt die Uhrzeit vom iPhone.";
const istLaufendePause = e => e.art === "Pausiert" && ende(e) === Infinity;
const beendbar = e => e.typ === "Pumpe" && e.art !== "Pausiert" && e.endeEingabe == null && e.bis - ende(e) <= FAST;      // „Vorzeitig beendet“ gibt es nur, wenn nichts anderes die Umstellung schon beendet hat
const loestAb = t => pumpen().find(e => abs(e) <= t && ende(e) > t && (e.endeEingabe == null || e === laufend()));
const skala = () => Math.max(6, ...W.eintraege.flatMap(e => [e.du || 0, e.loop || 0]));
const name = e => e.typ === "Pumpe" ? (e.art === "Pausiert" ? "Pumpe pausiert" : `Basal ${e.text}`) : e.typ === "Zucker" ? `Zucker ${e.wert} mg/dL` : e.typ === "Korrektur" ? "Korrektur" : `${e.typ}, ${e.g} g`;
const nachZeit = (a, b) => abs(b) - abs(a) || (b.typ === "Pumpe") - (a.typ === "Pumpe") || name(a).localeCompare(name(b)) || (b.du || 0) - (a.du || 0);      // Neues zuerst. In derselben Minute zählt nicht, was sie zuerst eingetragen hat
const spanne = e => ende(e) === Infinity ? `seit ${zeitVon(abs(e))}` : ende(e) - abs(e) >= 1440 ? vonBis(abs(e), ende(e)) : `${uhr(abs(e))} bis ${uhr(ende(e))}`;
const verzText = (d, sp, st) => `${z(Math.max(0, d - sp))} IE sofort, ${z(sp)} IE verteilt über ${z(st, 0)} h`;
// Die Sätze aus dem Vertrag mit dem Kern (bau/bruecke.md, 10.2). Wortlaut nicht ändern
const SATZ = {
  rechnet: "Gespeichert. Loop rechnet noch.",
  dauert: "Das dauert einen Moment.",
  schonDa: "Das ist schon gespeichert. Stimmt etwas nicht, tipp auf „Eintrag ändern“.",
  abgelehnt: "Nicht gespeichert. Geh zurück und prüf deine Angaben. Klappt es nicht, schreib Kevin.",
  geaendert: "Das hat sich gerade geändert. Bitte lies es nochmal."
};
const GRUND = {
  unklar: "Kein Vorschlag. Loop konnte da nicht rechnen.",
  keinsensor: "Kein Vorschlag. Es war noch kein Sensor verbunden.",
  alt: "Kein Vorschlag. Der letzte Zuckerwert war älter als 15 Minuten.", nachtrag: "Nachgetragen. Dafür gibt es keinen Vergleich mit Loop.",
  verz: "Ein Teil wurde verzögert abgegeben. Dafür gibt es keinen Vergleich mit Loop.", geaendert: "Der Eintrag wurde geändert. Dafür gibt es keinen Vergleich mit Loop.",
  finger: "Der Fingertest dazu wurde gelöscht. Dafür gibt es keinen Vergleich mit Loop.",
  get lernt() { return "Noch kein Vergleich. Loop kennt dein Insulin von vor dem Start nicht. Los geht es am " + datumLang(tagNr(LERNTBIS())) + " um " + uhr(LERNTBIS()) + " Uhr."; }
};
// Notiz mit Art, freiwillig: Art und Zeiten stehen als `umstaende` in der Datendatei, der Text nur in der Notizen-Datei. Loop rechnet nicht damit
const ARTEN = { sport: "Sport", krank: "Krank", auswaerts: "Auswärts gegessen", periode: "Periode", stress: "Stress", alkohol: "Alkohol", schwer: "Hilfe gebraucht", pod: "Pod gewechselt", eigene: "Eigene" };
const mitEnde = art => !!art && !["schwer", "pod"].includes(art);      // die zwei sind Zeitpunkte
const umstandVon = n => (n?.umstand && W.umstaende.find(u => u.id === n.umstand)) || null;
const umstandText = u => `${ARTEN[u.art]}, ${u.ende == null ? zeitVon(u.beginn) : vonBis(u.beginn, u.ende)}`;
const notizEnde = s => mitEnde(s.notizart) ? s.notizende : null;
const notizWann = s => s.notizid != null ? zeitVon(JETZT - s.vor) : zeitText(s.vor);
const notizZeile = s => s.notiztext.length >= 1000 ? sperrt("Mehr passt nicht hinein. Speicher das und schreib eine zweite Notiz.") : offenZeile(notizOffen(s));
// Der Kern nimmt ein Ende erst 5 Minuten nach dem Beginn an. Über die Knöpfe kommt ein früheres nie zustande, darum ist das nur die letzte Sperre
const endeZuFrueh = s => notizEnde(s) != null && notizEnde(s) - (JETZT - s.vor) < 5;
const notizOffen = s => s.notizart && s.notizart !== "eigene" || s.notiztext.trim() ? endeZuFrueh(s) ? "ein Ende nach dem Beginn" : "" : s.notizart ? "was es war" : "dein Text";
// Die Notiz allein nimmt nichts aus dem Vergleich, das macht nur „Besonderer Tag“ im Verlauf. Ist er dort schon markiert, steht nichts da. „Krank“ ohne Ende gilt bis heute, Sport und Alkohol nur für den Tag des Beginns
const zaehltMit = (art, von, bis) => { if (!["sport", "krank", "alkohol"].includes(art)) return ""; const tage = []; for (let n = tagNr(von); n <= tagNr(bis); n++) if (!W.besonders[tagSchluessel(n)]) tage.push(n); return !tage.length ? "" : `<p class="leise">${tage.length > 1 ? "Diese Tage zählen beim Vergleich trotzdem mit. Soll einer" : "Der Tag zählt beim Vergleich trotzdem mit. Soll er"} nicht mitzählen, tipp danach im Verlauf auf „Besonderer Tag?“.</p>`; };
const notizAnders = s => { const n = W.notizen.find(n => n.id === s.notizid), u = umstandVon(n); return s.notiztext.trim() !== s.notizalt || s.notizart !== (u?.art ?? null) || notizEnde(s) !== (u?.ende ?? null) || !!n && !!s.notizart && JETZT - s.vor !== abs(n); };
const NULLGRUND = { tief: "Der Zucker könnte laut Rechnung unter deine Sicherheitsgrenze fallen. Behalte ihn wie immer in der Dexcom-App im Blick.", bereich: "Der Zucker landet laut Rechnung am Ende nicht über deinem Korrekturbereich.", unter_bereich: "Der Zucker landet laut Rechnung am Ende unter deinem Korrekturbereich.", klein: "Laut Rechnung hätte es weniger als 0,05 IE gebraucht. Das ist der kleinste Schritt deiner Pumpe." };
const paar = e => { const m = skala(), b = (k, t, v) => `<div class="balken"><span class="${k}">${t}</span><i class="${k}" style="width:${v / m * 100}%${v ? "" : ";min-width:0"}"></i><b>${z(v)} IE</b></div>`; return `<div class="paar">${b("du", "Du", e.du)}${e.loop == null ? "" : b("loop", "Loop", e.loop)}</div>`; };
// Loops Zahl hat drei Zustände (`vergleich`): „rechnet“, „da“ und „keiner“ mit einem Grund. Zuerst ist die Dosis gespeichert, erst danach rechnet Loop
const rechnet = e => e.vergleich === "rechnet", hatZahl = e => e.loop != null || rechnet(e);      // auch solange er rechnet, gehört zu diesem Eintrag ein Vergleich
const hatAendern = e => e.typ !== "Pumpe" && e.typ !== "Zucker";      // nur Dosis und Essen haben „Eintrag ändern“
const bewertbar = e => e.loop != null && !e.gekappt;
const offenNote = e => bewertbar(e) && !e.note;
const neuGeht = e => JETZT - abs(e) <= (e.typ === "Zucker" ? 360 : 1440);      // so weit zurück lässt sich neu eintragen
const ohneDosis = e => e.typ === "Nur Essen" || e.typ === "Zucker";
const noteText = e => e.typ === "Zucker" ? "Fingertest" : e.typ === "Nur Essen" ? [e.hypo ? "Gegen Unterzucker" : "", e.tempo && e.tempo !== "normal" ? `wirkt ${e.tempo}` : ""].filter(Boolean).join(", ") : e.gekappt ? "Ohne Bewertung, Loop am maximalen Bolus" : rechnet(e) ? "Loop rechnet noch" : !bewertbar(e) ? "Ohne Vergleich" : e.note ? `Loops Vorschlag: ${e.note}` : "Noch nicht bewertet";
const extra = e => [e.pen ? "Pen oder Spritze" : "", e.typ === "Mahlzeit" && e.tempo && e.tempo !== "normal" ? `Essen wirkt ${e.tempo}` : "", e.essvor ? `Gegessen ${essZeit(e.essvor)}` : "", e.verz ? verzText(e.du, e.spaeter, e.std) : "", e.abbruch ? `Abgebrochen ${umVon(abs(e) + Math.round(e.std * 60))}` : ""].filter(Boolean).join(". ");
const zeile = (e, kurz) => `<button data-tu="oeffne" data-w="${e.id}"><div class="zeile"><b>${name(e)}</b><span class="leise pfeil">${kurz ? zeitVon(abs(e)) : uhr(abs(e))}</span></div>${e.typ === "Pumpe" ? `<span class="leise">${spanne(e)}</span>` : ohneDosis(e) ? `<span class="leise">${noteText(e)}</span>` : kurz ? `<span class="du"><b>${z(e.du)} IE</b></span>${extra(e) ? `<br><span class="leise">${extra(e)}</span>` : ""}${offenNote(e) ? `<br><span class="bewerten">Jetzt bewerten</span>` : ""}${marke(e) ? `<br><span class="bewerten">${marke(e)}</span>` : ""}` : `${paar(e)}${extra(e) ? `<p class="leise" style="margin-top:8px">${extra(e)}</p>` : ""}${marke(e) ? `<span class="bewerten">${marke(e)}</span><br>` : ""}${offenNote(e) ? `<span class="bewerten">Jetzt bewerten</span>` : `<p class="leise" style="margin-top:${extra(e) ? 0 : 8}px">${noteText(e)}</p>`}`}</button>`;

const zahl = q => /\d/.test(q.g);      // eine Zahl kann auch ohne Pfeil kommen, G7GlucoseMessage.swift:115
const fingerTests = () => W.eintraege.filter(e => e.typ === "Zucker").sort((a, b) => abs(b) - abs(a));
// Was gerade als Zucker angezeigt wird, überall gleich
// Was der Sensor sagt, geprüft mit der eigenen Uhr. Alle Regeln fragen hier, nie ZUCKER() direkt
// - Ab 15 Minuten gilt ein Wert nicht mehr als jetzt, auch wenn kein neuer Stand kommt. Kommt er aus der Zukunft, wurde die Uhr zurückgestellt, und sein Alter ist nicht zu wissen (Vertrag 4.3)
// - „alt“ ohne letzten Wert heißt: Loop hat noch keinen einzigen bekommen. Dann steht „Noch kein Sensor verbunden“ da (T24), und die Seite bleibt zu bedienen
const zucker = () => {
  const q = ZUCKER(), gilt = ["wert", "tief", "hoch"].includes(q.zustand);
  if (gilt && (JETZT - q.zeit >= 15 || q.zeit > JETZT + 1)) return { zustand: "alt", letzter: { wert: q.zustand === "wert" ? q.wert : q.zustand.toUpperCase(), zeit: q.zeit } };
  if (q.zustand === "alt" && !q.letzter) return { ...q, zustand: "kein_sensor" };
  return q;
};
// „ vor 3 Min.“, nie ein Alter unter 0. Mehr als eine Minute in der Zukunft: gar keines
const alter = (zeit, wort = "Min.") => zeit > JETZT + 1 ? "" : ` vor ${Math.max(0, JETZT - zeit)} ${wort}`;
const istAlt = () => ["alt", "waermt"].includes(zucker().zustand);
const Z = () => {
  const q = zucker();
  if (q.zustand === "suche") return { g: "– –", a: "Sensor wird gesucht", weg: true };
  if (q.zustand === "kein_sensor") return { g: "– –", a: "Noch kein Sensor verbunden", weg: true };
  if (q.zustand === "waermt") return { g: "– –", a: `Neuer Sensor wärmt auf${q.erster == null ? "" : `, erster Wert gegen ${uhr(q.erster)}`}`, weg: true };
  if (q.zustand === "alt") return { g: "– –", a: `Letzter Wert ${q.letzter.wert}${alter(q.letzter.zeit)}`, weg: true, rat: !IST("bluetooth_aus") };
  if (q.zustand === "tief") return { g: "TIEF", art: "tief", a: `Unter dem Messbereich,${alter(q.zeit)}`, rat: !IST("bluetooth_aus") };
  if (q.zustand === "hoch") return { g: "HOCH", art: "hoch", a: `Über dem Messbereich,${alter(q.zeit)}`, rat: !IST("bluetooth_aus") };      // ist Bluetooth aus, bekommt auch die Dexcom-App nichts (Entscheidung 40)
  const art = q.wert < 70 ? "tief" : q.wert > 180 ? "hoch" : "";
  return { g: String(q.wert), art, wort: [art, q.wort].filter(Boolean).join(", "), pfeil: q.pfeil, a: alter(q.zeit).trim() };
};
const faellt = () => Z().art === "tief" || ["↓", "⇊"].includes(zucker().pfeil);      // tief oder schnell fallend
// Volle Stunden unter der Kurve, jede zweite, die letzte mindestens eine Stunde vor „jetzt“
const stundenstriche = ab => { const l = [], letzte = JETZT - 60; for (let m = letzte - rund(NULLPUNKT + letzte + hier(letzte)) % 60; m > ab + 5; m -= 120) l.unshift(m); return l; };
function kurve() {
  const reihe = KURVE(), w = reihe.map(x => x[1]), alt = istAlt(), q = Z();
  const B = 393, H = 200, L = 36, R = 18, O = 10, U = 44, lo = Math.min(54, ...w.map(v => v - 4)), hi = Math.max(216, ...w.map(v => v + 24));
  const t0 = JETZT - 350, X = m => L + (m - t0) / 350 * (B - L - R), Y = v => H - U - (v - lo) / (hi - lo) * (H - U - O), pkt = reihe.map(([m, v]) => [X(m), Y(v)]);
  // Mehr als 16 Minuten ohne Wert sind eine Lücke, dort steht keine Linie. Ein einzelner Wert ist ein Punkt
  const stuecke = [];
  reihe.forEach(([m], i) => i && m - reihe[i - 1][0] <= 16 ? stuecke.at(-1).push(pkt[i]) : stuecke.push([pkt[i]]));
  const linie = pkt => { let d = `M${pkt[0]}`; for (let i = 1; i < pkt.length; i++) { const a = pkt[i - 2] || pkt[i - 1], b = pkt[i - 1], c = pkt[i], e = pkt[i + 1] || c; d += ` C${b[0] + (c[0] - a[0]) / 6} ${b[1] + (c[1] - a[1]) / 6} ${c[0] - (e[0] - b[0]) / 6} ${c[1] - (e[1] - b[1]) / 6} ${c[0]} ${c[1]}`; } return pkt.length > 1 ? d : d + "h0"; };
  const d = stuecke.map(linie).join(" ");
  let zuletzt = -99;
  const boli = [...W.eintraege.filter(e => e.du && abs(e) >= t0).reduce((m, e) => m.set(abs(e), (m.get(abs(e)) || 0) + e.du), new Map())].sort((a, b) => a[0] - b[0]).map(([um, ie]) => { const x = X(um), tx = Math.min(x, B - 26), zeig = tx - zuletzt >= 44; if (zeig) zuletzt = tx; return `<line x1="${x}" x2="${x}" y1="${O}" y2="${H - U + 5}" stroke="var(--du)" stroke-width="1.5" stroke-dasharray="2 4"/>${zeig ? `<text x="${tx}" y="${H - U + 18}" text-anchor="middle" style="fill:var(--du);font-weight:700">${z(ie)} IE</text>` : ""}`; }).join("");      // zwei Dosen in derselben Minute: eine Linie mit der Summe
  return `<div class="kurve"><svg viewBox="0 0 ${B} ${H}" role="img" aria-label="Zuckerverlauf der letzten sechs Stunden. ${!w.length ? "Keine Werte" : `Höchster Wert ${Math.max(...w)}, tiefster ${Math.min(...w)}`}, ${alt ? (l => l ? `letzter Wert ${l.wert}${alter(l.zeit, "Minuten")}` : "der erste kommt bald")(zucker().letzter) : `jetzt ${zahl(q) ? q.g + " Milligramm pro Deziliter" + (q.wort ? ", " + q.wort : "") : q.art === "tief" ? "unter dem Messbereich" : "über dem Messbereich"}`}.">
    <rect x="${L}" y="${Y(180)}" width="${B - L}" height="${Y(70) - Y(180)}" fill="var(--band)"/>${[180, 70].map(v => `<line x1="${L}" x2="${B}" y1="${Y(v)}" y2="${Y(v)}" stroke="var(--linie)"/><text x="${L - 7}" y="${Y(v) + 4}" text-anchor="end">${v}</text>`).join("")}
    <text x="${B - 8}" y="${Y(180) + 16}" text-anchor="end" style="fill:none">​</text>${boli}<text x="${B - 8}" y="${Math.max(0, ...w.slice(-7)) > 155 ? Y(70) - 7 : Y(180) + 16}" text-anchor="end" style="fill:var(--band-text);stroke:var(--band);stroke-width:5;paint-order:stroke">Zielbereich</text>
    ${A.design === "tagebuch" ? [105, 145].map(v => `<line x1="${L}" x2="${B}" y1="${Y(v)}" y2="${Y(v)}" stroke="var(--linie)" stroke-dasharray="1 4"/>`).join("") : ""}${A.design === "zitrone" ? pkt.slice(0, -1).map(q => `<circle cx="${q[0]}" cy="${q[1]}" r="3.6" fill="var(--text)"/>`).join("") : `<path d="${d}" fill="none" stroke="var(--text)" stroke-width="${{ klar: 3, tagebuch: 1.8, kontrast: 5 }[A.design]}" stroke-linecap="round"/>`}${alt || !pkt.length ? "" : `<circle cx="${pkt.at(-1)[0]}" cy="${pkt.at(-1)[1]}" r="6.5" fill="var(--text)" stroke="var(--grund)" stroke-width="3"/>`}${fingerTests().filter(e => abs(e) >= t0).map(e => `<circle cx="${X(abs(e))}" cy="${Math.max(O, Math.min(H - U, Y(e.wert)))}" r="6" fill="var(--grund)" stroke="var(--text)" stroke-width="3"/>`).join("")}
    ${stundenstriche(t0).map(m => `<text x="${X(m)}" y="${H - 6}" text-anchor="middle">${+uhrHier(m).slice(0, 2)} Uhr</text>`).join("")}<text x="${B - 8}" y="${H - 6}" text-anchor="end">jetzt</text></svg></div>`;
}
const wert = () => Z().g + (Z().pfeil ? ` <span aria-hidden="true">${Z().pfeil}</span>` : "");
const RAT = " Schau in die Dexcom-App.";
const titel = t => `<div class="titel"><h3>${t}</h3><button class="rund breit" aria-label="Notiz an Kevin" data-tu="notiz">${icon("stift", 19)}Notiz</button></div>`;
const tabs = a => `<nav class="tabs" aria-label="Bereiche">${[["heute", "Heute"], ["verlauf", "Verlauf"], ["daten", "Daten"], ["einstellungen", "Einstellungen"]].map(([k, t]) => `<button data-tu="tab" data-w="${k}" ${a === k ? 'aria-current="page"' : ""}>${icon(k, 23)}${t}</button>`).join("")}</nav>`;
const pumpenstand = () => { const p = laufend(); return !p ? "" : `<div class="pumpenstand"><div><b>${name(p)}</b><p class="leise">${spanne(p)}, von dir notiert</p></div><button data-tu="laeuft">${p.art === "Pausiert" ? "Läuft wieder" : "Vorzeitig beendet"}</button></div>`; };

const fingerKnopf = () => { const f = fingerTests()[0]; return `<button class="nebenknopf" data-tu="fingertest">${f ? `Fingertest ${zeitVon(abs(f))}: ${f.wert}. Neuen eintragen` : "Zucker vom Fingertest eintragen"}</button>`; };
// Welcher Hinweis gerade dran ist, sagt HINWEIS(), die Reihenfolge steht im Bauplan bei T23. Höchstens ein Hinweis auf einmal, der wichtigste zuerst
function wichtig() {
  const h = { bluetooth_aus: ["Bluetooth ist aus", "Auch die Dexcom-App bekommt keine Werte und gibt <b>keinen Alarm</b>. Schalte es ein und miss bis dahin am Finger. Deine Pumpe ist nicht betroffen."],
    bluetooth_verboten: ["Loop Test darf Bluetooth nicht benutzen", "Darum kommen hier keine Zuckerwerte. Die Dexcom-App und deine Pumpe sind nicht betroffen.", ["iphone", "", "iPhone-Einstellungen öffnen"]],
    uhr_falsch: ["Uhr an deinem iPhone stimmt nicht", "Stell sie auf „Automatisch einstellen“, sonst passen deine Einträge nicht. Deine Pumpe ist nicht betroffen."],
    aenderung_fehlt: ["Deine letzte Änderung fehlt vielleicht.", "Schau im Verlauf nach.", ["hinweisweg", "", "Verstanden"]],
    uhr_neu: ["Neue Uhrzeit am iPhone", "Durch Zeitumstellung oder Reise. Zeigt deine Pumpe jetzt dieselbe Uhrzeit? " + UHR_AB, ["pumpenuhr", "ja", "Ja, dieselbe"], ["pumpenuhr", "nein", "Nein, eine andere"]],
    laeuft_bald_ab: [`App läuft am ${ablauf()} ab`, "Bitte Daten senden und bei Kevin melden. Deine Pumpe ist nicht betroffen.", ["tab", "daten", "Zu den Daten"]],
    zucker_steigt: ["Dein Zucker steigt", "Dazu ist nichts eingetragen. Hast du etwas gegessen oder abgegeben?", ["eintragen", "", "Eintragen"], ["hinweisweg", "", "Nein"]],
    senden: ["Bitte Daten an Kevin senden", W.geteilt == null ? "Du hast noch nie gesendet." : `Das war zuletzt ${geteiltText()}.`, ["tab", "daten", "Zu den Daten"]],
    update: ["Zeit für ein Update", "Öffne TestFlight. Gibt es eine neue Version, tippe auf „Aktualisieren“ und öffne Loop Test danach einmal. Lösch die App nicht, sonst sind die Daten weg."],
    mitteilungen_aus: ["Mitteilungen sind aus", "Die App kann dir nicht sagen, wenn keine Zuckerwerte mehr kommen.", ["iphone", "", "iPhone-Einstellungen öffnen"]] }[HINWEIS()], ernst = ["bluetooth_aus", "bluetooth_verboten", "uhr_falsch", "mitteilungen_aus", "laeuft_bald_ab", "aenderung_fehlt"].includes(HINWEIS());
  if (!h) return "";
  return `<div class="wichtig ${ernst ? "ernst" : ""}" role="status">${icon("info", 24)}<div class="was"><b>${h[0]}</b><br><span>${h[1]}</span></div>${h[2] ? `<div class="reihe">${h.slice(2).map(([tu, w, t], i) => `<button class="${i ? "zweite" : ""}" data-tu="${tu}" data-w="${w}">${t}</button>`).join("")}</div>` : ""}</div>`;
}
// Wie viel seit dem letzten Senden dazukam, zählt NEUSEITDEM()
const neuSeitdem = () => {
  const n = NEUSEITDEM();
  if (n.alles) return "alles";
  const teile = [n.eintraege && `${n.eintraege} ${n.eintraege === 1 ? "Eintrag" : "Einträge"}`, n.notizen && `${n.notizen} ${n.notizen === 1 ? "Notiz" : "Notizen"}`].filter(Boolean);
  return teile.join(", ") || (n.sonst ? "Änderungen" : "nichts");
};
const geteiltText = () => W.geteilt == null ? "noch nie" : tagNr(W.geteilt) === tagHeute() ? "heute, " + uhr(W.geteilt) : "am " + datumLang(tagNr(W.geteilt));
function ansicht(s) {
  // Kein Stand lesbar: Die App schreibt nichts, darum gibt es hier auch nichts anderes zu tun
  if (IST("unlesbar")) return `<div class="inhalt"><div class="wichtig ernst" role="status">${icon("info", 24)}<div class="was"><b>Deine Einträge lassen sich gerade nicht lesen.</b><br><span>Lösch die App nicht, schreib Kevin.</span></div><div class="reihe"><button data-tu="vorbereiten">Dateien an Kevin senden</button></div></div></div>`;
  if (s.ansicht === "verlauf") {
    const offen = W.eintraege.filter(offenNote).length;
    return `<div class="inhalt">${titel("Verlauf")}<p class="leise" style="margin-bottom:12px">${!W.eintraege.length ? "Hier erscheinen deine Einträge." : offen ? `${offen} ${offen === 1 ? "Eintrag wartet" : "Einträge warten"} auf deine Bewertung.` : W.eintraege.some(bewertbar) ? "Alles bewertet." : "Noch nichts zu bewerten."}</p>${[...new Set([tagHeute(), ...W.eintraege.map(e => tagNr(abs(e)))])].sort((a, b) => b - a).map(n => [n, tagSchluessel(n), W.eintraege.filter(e => tagNr(abs(e)) === n)]).map(([n, t, l]) => `<div class="tagkopf"><h4>${tagTitel(n)}</h4><button data-tu="besonders" data-w="${t}" aria-pressed="${!!W.besonders[t]}">${W.besonders[t] ? "✓ Besonderer Tag" : "Besonderer Tag?"}</button></div>${W.besonders[t] ? '<p class="leise" style="margin:-4px 0 8px">Sport, krank, Alkohol oder Problem mit dem Pod. Bitte trotzdem alles eintragen, der Tag zählt nur beim Vergleich nicht mit.</p>' : ""}${l.length ? "" : '<p class="leise" style="margin-bottom:18px">Noch nichts eingetragen.</p>'}<div class="liste">${l.sort(nachZeit).map(e => zeile(e)).join("")}</div>`).join("")}</div><div class="fuss">${tabs("verlauf")}</div>`;
  }
  if (s.ansicht === "einstellungen") return `<div class="inhalt">${titel("Einstellungen")}
    <h4>Hilfe</h4><p class="hinweis"><b>Unterzucker oder Pumpenproblem:</b> dein Arztplan, im Notfall die 144. Warte dabei nie auf Kevin. Er sieht nichts live und sagt dir keine Dosis. Dosiere nie nach Loops Zahl.<br><b>App geht nicht:</b> Kevin.<br><b>Etwas ist komisch:</b> oben auf „Notiz“ tippen.<br><b>Das Steuergerät zeigt andere Zahlen:</b> Loop rechnet mit einer Kurve über 6 Stunden. Dein Steuergerät zieht gleichmäßig ab, bis die dort eingestellte Dauer um ist. Darum kann bei „Wirkt noch“ mehr oder weniger stehen als an der Pumpe, und auch Loops Vorschlag kann anders sein. Das ist kein Fehler.</p>
    <h4>Diese App</h4><div class="liste"><button class="reihe-knopf" data-tu="aussehen"><span>Aussehen${klein("Foto, Sperrbildschirm")}</span><b class="pfeil">${DESIGNS[A.design]}</b></button><button class="reihe-knopf" data-tu="meldungen"><span>Meldungen</span><b class="pfeil"></b></button><button class="reihe-knopf" data-tu="tipps"><span>Damit nichts fehlt</span><b class="pfeil"></b></button></div>
    <h4>Sensor und Pumpe</h4><div class="liste"><button class="reihe-knopf" data-tu="verbinden"><span>Dexcom G7${klein({ suche: "Wird gesucht", kein_sensor: "Noch kein Sensor", waermt: "Wärmt auf" }[zucker().zustand] || (istAlt() ? `Letzter Wert${alter(zucker().letzter.zeit) || " " + zucker().letzter.wert}` : alter(zucker().zeit).trim().replace("v", "V")))}</span><b class="pfeil">${{ suche: "", kein_sensor: "Verbinden", alt: "Neu suchen" }[zucker().zustand] ?? "Verbunden"}</b></button><button class="reihe-knopf" data-tu="werteblatt"><span>Deine Werte${klein("Basalrate, Korrektur, Grenzen")}</span><b class="pfeil"></b></button><button class="reihe-knopf" data-tu="insulinblatt"><span>Insulin in der Pumpe${W.insulinAlt.length ? klein(`seit ${zeitVon(W.insulinAlt.at(-1).bis)}`) : ""}</span><b class="pfeil">${W.insulin}</b></button><button class="reihe-knopf" data-tu="pumpenuhrblatt"><span>Uhr an der Pumpe${W.pumpenuhr.seit == null ? "" : klein(`seit ${zeitVon(W.pumpenuhr.seit)}`)}</span><b class="pfeil">${pumpeGleich() ? "wie am iPhone" : "andere Zeit"}</b></button></div><p class="leise fusszeile">Dein Omnipod DASH bleibt getrennt. Du bedienst ihn wie immer.</p>
    <p class="leise fusszeile">${ANGABE().fassung}, läuft bis ${ablauf()}. Kevin schickt dir rechtzeitig eine neue Version.</p></div>
    <div class="fuss">${tabs("einstellungen")}</div>`;
  if (s.ansicht === "daten") return `<div class="inhalt">${titel("Daten")}
    <div class="liste erste"><div class="zeile"><span>Zuletzt gesendet</span><b>${geteiltText()}</b></div><div class="zeile"><span>Neu seitdem</span><b>${neuSeitdem()}</b></div></div><p class="leise fusszeile">Bitte alle 2 bis 3 Tage senden.</p>
    <h4>Notizen an Kevin</h4>${W.notizen.length ? `<div class="liste">${[...W.notizen].sort((a, b) => abs(b) - abs(a)).map(n => `<button data-tu="notizoeffne" data-w="${n.id}">${umstandVon(n) ? `<b>${umstandText(umstandVon(n))}</b>` : ""}${n.text ? `<span class="notiztext">${esc(n.text)}</span>` : ""}<span class="zeile"><span class="leise">${umstandVon(n) ? "" : zeitVon(abs(n)) + ", "}${n.neu ? "<b>noch nicht gesendet</b>" : "gesendet"}</span><span class="pfeil"></span></span></button>`).join("")}</div>` : `<p class="leise unterzeile">Noch keine. Fällt dir etwas Komisches auf, tipp oben auf „Notiz“.</p>`}
    <h4>In der Datei</h4><div class="liste"><div class="zeile"><span>Zeitraum</span><b>ganzer Test, ${(n => n === 1 ? "1 Tag" : n + " Tage")(ANGABE().tage)}</b></div><div class="zeile"><span>Zuckerwerte</span><b>${ANGABE().zuckerwerte.toLocaleString("de-DE")}</b></div><div class="zeile"><span>Deine Einträge</span><b>${W.eintraege.length}</b></div><div class="zeile"><span>Bewertungen</span><b>${W.eintraege.filter(e => e.note).length} von ${W.eintraege.filter(bewertbar).length}</b></div></div><p class="leise fusszeile">Dazu kommen Loops Vorschläge, wann Loop gerechnet hat, deine Werte aus der App und Gerätedaten wie iPhone-Modell und App-Version. Deine Notizen kommen mit, der Text als eigene Datei. Dein Name steht nicht drin.</p>
    <div class="liste"><button class="reihe-knopf" data-tu="testende"><span>Test beenden</span><b class="pfeil"></b></button></div><p class="leise fusszeile">Lösch die App nicht vorher, sonst sind die Daten weg.</p></div>
    <div class="fuss"><button class="haupt neutral" data-tu="vorbereiten">${icon("daten", 22)}Daten an Kevin senden</button>${tabs("daten")}</div>`;
  const q = Z(), neu = [...W.eintraege].sort(nachZeit);
  const oben = zucker().zustand === "suche" ? `<div class="leer-karte" style="margin-bottom:20px"><span class="kreis">${icon("sensor", 30)}</span><h4>Sensor wird gesucht</h4><p>Das kann bis zu 15 Minuten dauern. Du musst nicht warten.</p></div>${fingerKnopf()}` : zucker().zustand === "kein_sensor" ? `<div class="leer-karte" style="margin-bottom:20px"><span class="kreis">${icon("sensor", 30)}</span><h4>Noch kein Sensor verbunden</h4><p>Verbinde deinen Dexcom G7, dann siehst du hier deinen Zucker.</p><button class="haupt neutral" data-tu="verbinden">Sensor verbinden</button></div>${fingerKnopf()}`
    : `<div class="zucker ${zahl(q) ? "" : q.weg ? "fehlt" : "wort"} ${q.art || ""}"><b>${q.g}</b><span>${zahl(q) ? `mg/dL${q.wort ? `, <span class="lage">${q.wort}${q.pfeil ? `\u00a0<span aria-hidden="true">${q.pfeil}</span>` : ""}</span>` : ""}` : ""}<small><span class="wo">${q.a}${zahl(q) ? ", Dexcom G7" : ""}</span>${q.rat ? `<span class="rat">${RAT}</span>` : ""}</small></span></div>${kurve()}${q.weg || q.rat ? fingerKnopf() : ""}`;
  return `<div class="inhalt ${istAlt() ? "alt" : ""}">${titel("Heute")}${wichtig()}${oben}
    ${pumpenstand()}<div class="aktiv"><button data-tu="wirkt"><span class="zeile"><span>Wirkt noch</span><span class="pfeil">${!WIRKT() ? "<b>–</b>" : `<b>${z(WIRKT().insulin)} IE</b>, <b>${z(WIRKT().essen, 0)} g</b>`}</span></span><small>Laut deinen Einträgen, nicht zum Dosieren</small></button></div>
    <h4>Letzte Einträge</h4>${neu.length ? `<div class="liste">${neu.filter((e, i) => i < 3 || abs(e) > JETZT - 1440 && marke(e)).map(e => zeile(e, true)).join("")}</div><p class="leise unterzeile fusszeile">Nur was du hier eingetragen hast. Ob ein Bolus lief, zeigt deine Pumpe.</p>` : `<p class="leise unterzeile">Noch keine Einträge. Trag jede Mahlzeit und jede Dosis ein.</p>`}</div>
    <div class="fuss"><button class="haupt" data-tu="eintragen">${icon("plus", 22)}Eintragen</button>${tabs("heute")}</div>`;
}

const MELDEPLATZ = "<!--Meldung-->";      // hier steht im Blatt eine kurze Meldung als eigene Zeile, damit sie nichts verdeckt
const kopf = (t, links = "", rechts = "") => `<div class="blattkopf">${links || "<span></span>"}<h3>${t}</h3>${rechts || "<span></span>"}</div>${test}${MELDEPLATZ}`;
const notizKnopf = `<button class="rechts" aria-label="Notiz an Kevin" data-tu="notiz">${icon("stift", 19)}Notiz</button>`;
const blattHuelle = (t, links, rumpf, fuss = "", rechts = "") => `<div class="schleier"></div><div class="blatt" role="dialog" aria-label="${t}">${kopf(t, links, rechts)}<div class="rumpf">${rumpf}</div>${fuss}</div>`;
const aktion = (i, tief = true) => `<div class="aktion ${tief ? "tief" : ""}">${i}</div>`;
const schliessen = t => `<button data-tu="abbrechen">${t}</button>`;
const zurueck = `<button data-tu="blattzurueck">Zurück</button>`;
const sperrt = t => `<p class="warn" role="status" style="margin-bottom:8px">${t}</p>`;   // steht direkt über dem grauen Knopf
const favOffen = s => { const g = lies(s.favg), f = [s.favname.trim() ? "" : "der Name", g ? "" : "Kohlenhydrate"].filter(Boolean).join(" und "); return [g > 250 ? sperrt("Mehr als 250 g nimmt Loop nicht an. Stimmt die Zahl?") : offenZeile(f), !!f || g > 250]; };
const offenZeile = t => t ? `<p class="fehlt">Noch offen: ${t}</p>` : "";
const geraet = (sym, n, t, gut) => `<div class="geraet"><span class="kreis">${icon(sym, 26)}</span><div><b>${n}</b><p class="leise">${t}</p></div>${gut ? `<span class="stand">${icon("haken", 18)}Verbunden</span>` : ""}</div>`;
const schalter = (tu, t, an, w) => `<button class="option" role="switch" aria-checked="${an}" data-tu="${tu}"${w ? ` data-w="${w}"` : ""}><span>${t}</span><span class="umschalter"></span></button>`;
const feldZeile = (k, t, e, v, an, blau) => `<button class="feld ${blau ? "eigen" : ""}" data-tu="feld" data-w="${k}" aria-pressed="${an}" ${v ? "" : `aria-label="${t.replace(/<[^>]*>/g, " ")}, leer"`}><span>${t}</span><b class="${v ? "" : "leer"} ${blau && v ? "du" : ""}">${v || "–"} <span class="einheit">${e}</span></b></button>`;
const iso = t => { const m = Math.round(t), a = abstandUm(m); return new Date(ortszeit(m) * 60000).toISOString().slice(0, 16) + ":00" + (a < 0 ? "-" : "+") + uhrzeit(Math.abs(a)); };
const bewerte = (e, note) => { e.bewertungen = [...(e.bewertungen || (e.note ? [{ zeit: iso(abs(e)), note: e.note }] : [])), { zeit: iso(JETZT), note }]; e.note = note; };
const SEITEN = { heute: "Heute", verlauf: "Verlauf", daten: "Daten", einstellungen: "Einstellungen" };
const infozeile = ([a, b]) => `<div class="infozeile"><b>${a}</b><br><small class="leise">${b}</small></div>`;
const EINMAL = [["Hintergrundaktualisierung an", "Sonst fehlen Werte in der Nacht."], ["Live-Aktivitäten erlaubt", "Zeigt den Zucker auf dem Sperrbildschirm."], ["Im Fokus „Schlafen“ erlaubt", "Sonst kommen nachts keine Meldungen an."]];
const iphoneKnopf = `<button class="reihe-knopf" data-tu="iphone"><span>iPhone-Einstellungen öffnen</span><b class="pfeil"></b></button>`;
const UHR_AB = "Bis 2 Minuten Unterschied ist es dieselbe.", UHR_NUR_APP = "An der Pumpe verstellst du dafür nichts.";      // steht auf jedem Weg zur Pumpenuhr
const UHR_STOPPT = "Beim Umstellen stoppt die Pumpe das Insulin. <b>Tipp dort danach auf „JA“,</b> von selbst startet sie nicht.";      // Handbuch Seite 109 und 110
const klein = t => `<br><small class="leise">${t}</small>`;
const esc = t => String(t).replace(/[&<>"']/g, c => `&#${c.charCodeAt(0)};`);
// Wie lange das Essen wirkt: dieselben drei Stufen wie in Loop
const TEMPO = { schnell: ["schnell", "Saft, Traubenzucker, etwa 30 Min."], normal: ["normal", "die meisten Mahlzeiten, etwa 3 h"], langsam: ["langsam", "Pizza, sehr fettes Essen, etwa 5 h"] };
const essZeit = v => v === 0 ? "" : v > 0 ? `${v} Min. nach der Dosis` : `${-v} Min. vor der Dosis`;
const essText = s => TEMPO[s.tempo][0] + (s.art === "Mahlzeit" && s.essvor ? ", " + essZeit(s.essvor) : "");
const wertText = (n, zl) => { const d = WDEF[n], w = zl || W.werte[n]; if (!w) return "–"; if (d.art === "bereich") { const p = paare(w), t = q => `${q[0][1]} bis ${q[1][1]}`; return zl ? p.map(q => (p.length > 1 ? `ab ${uhrzeit(q[0][0])}: ` : "") + t(q)).join(", ") + " " + d.e : t([...p].reverse().find(q => q[0][0] <= pumpenMin(JETZT))); } return `${zl ? w.map(x => (w.length > 1 ? `ab ${uhrzeit(x[0])}: ` : "") + x[1]).join(", ") : [...w].reverse().find(x => x[0] <= pumpenMin(JETZT))[1]} ${d.e}`; };
const werteFehlen = () => [...Object.keys(WDEF).filter(n => !W.werte[n]), ...(W.pumpenuhr.gleich == null ? ["Uhr an der Pumpe"] : [])];
const werteListe = neu => { const zeig = (n, d, k = d.art === "einfach" ? 1 : (W.werte[n]?.length || 0) / (d.art === "bereich" ? 2 : 1), u = [d.c.startsWith("1 IE") ? d.c : k > 1 ? "gerade" : "", k > 1 ? `${k} Uhrzeiten` : ""].filter(Boolean).join(", ")) => `<button class="reihe-knopf" data-tu="wert" data-w="${n}"><span>${n}${u ? klein(u) : ""}</span><b class="pfeil">${wertText(n)}</b></button>`, l = loop => Object.entries(WDEF).filter(([, d]) => !!d.nurLoop === loop).map(([n, d]) => zeig(n, d)).join("");
  return `<h4>Wie an der Pumpe</h4><div class="liste">${l(false)}${neu ? `<button class="reihe-knopf" data-tu="pumpenuhrblatt"><span>Uhr an der Pumpe</span><b class="pfeil">${pumpeGleich() == null ? "–" : pumpeGleich() ? "wie am iPhone" : "andere Zeit"}</b></button>` : ""}</div><p class="leise">${neu ? "Vergleiche jede Zahl mit deiner Pumpe." : "Ändert dein Diabetesteam etwas: zuerst an der Pumpe umstellen, dann hier."}</p><h4>Nur für Loop</h4><div class="liste">${l(true)}</div><p class="leise">${neu ? "An der Pumpe gibt es diese beiden so nicht." : "Auch vom Diabetesteam. Diese beiden änderst du nur hier."}</p>`; };
const INSULIN = [["NovoRapid", "auch Trurapi, Kirsty, Insulin aspart Sanofi"], ["Humalog", "auch Admelog, Insulin lispro Sanofi"], ["Apidra", ""], ["Fiasp", ""], ["Lyumjev", ""]];
const insulinListe = g => `<div class="liste">${[...INSULIN, ["Meins steht nicht hier", ""]].map(([i, a]) => `<button class="reihe-knopf" data-tu="insulin" data-w="${i}" aria-pressed="${g === i}"><span>${i}${a ? klein(a) : ""}</span>${g === i ? icon("haken", 22) : ""}</button>`).join("")}</div>${g === "Meins steht nicht hier" ? '<p class="warn">Nicht raten. Frag dein Diabetesteam und sag Kevin Bescheid.</p>' : ""}`;
const vergleich = (e, offen) => { const m = Math.max(skala(), e.du) * 1.02; return `<div class="vergleich ${offen ? "offen" : ""}"><div class="spur"><div class="zeile"><span class="du" style="font-weight:600">Deine Dosis</span><b class="du">${z(e.du)} IE</b></div><div class="rinne"><i class="du" style="width:${e.du / m * 100}%"></i></div>${extra(e) ? `<span class="leise">${extra(e)}</span>` : ""}</div>${e.loop == null ? "" : `<div class="spur"><div class="zeile"><span class="loop" style="font-weight:600">Loops Vorschlag</span><b class="loop">${z(e.loop)} IE</b></div><div class="rinne"><i class="loop" style="width:${e.loop / m * 100}%"></i><span class="deckel"></span></div></div>`}</div>`; };
const NICHTS = e => `<p class="hinweis mit">${icon("info", 22)}<span><b>Ändere wegen dieser Zahl nichts.</b> Nicht nachspritzen. Es gilt dein Arztplan.</span></p>`;
function urteil(e, kurz) {
  const offen = offenes(e), vielleicht = hinweise(e).map(h => `<p>${h}</p>`).join(""), nochOffen = (t, knapp) => `<p${knapp ? ' class="nochoffen"' : ""}><b>Noch offen:</b> ${t}</p>`;
  if (e.loop == null) return `<p class="satz">${rechnet(e) ? SATZ.rechnet : GRUND[e.grund]}</p>${offen.map(o => nochOffen(o.text)).join("") + vielleicht || (rechnet(e) ? "" : "<p>Deine Dosis ist gespeichert. In dieser App ist nichts mehr zu tun.</p>")}`;
  const alle = [...offen, ...davorOffen(abs(e), pausenfehler(e))], nichts = (kurz ? alle.slice(0, 1).map(o => nochOffen(o.kurz, true)).join("") : alle.map(o => nochOffen(o.text)).join("") + vielleicht) + NICHTS(e);      // gleich nach dem Speichern nur eine Zeile, sonst rutscht der Text aus dem Bild
  if (e.gekappt) return `<p class="satz">Loops Vorschlag ist durch deinen maximalen Bolus von ${z(e.loop, 0)} IE begrenzt. Dafür gibt es keine Bewertung.</p>${nichts}`;
  const u = Math.round((e.loop - e.du) * 100) / 100;
  const t = e.loop === 0 ? "Loop hätte 0 IE vorgeschlagen." : Math.abs(u) < .05 ? "Loop hätte gleich viel vorgeschlagen." : `Loop hätte ${z(Math.abs(u))} IE ${u < 0 ? "weniger" : "mehr"} vorgeschlagen.`;
  return `<p class="satz">${t}</p>${e.loop === 0 && e.null0 ? `<p>${e.null0 === "tief" && ohneSensor() ? NULLGRUND.tief.split(". ")[0] + (IST("bluetooth_aus") || zucker().zustand === "waermt" ? ". Die Dexcom-App hat gerade keine Werte, miss am Finger nach." : ". Zeigt auch die Dexcom-App keine Werte, miss am Finger nach.") : NULLGRUND[e.null0]}</p>` : ""}${nichts}<p style="font-weight:600">Dein Gefühl: Loops ${z(e.loop)} IE wären für dich gewesen:</p><div class="noten">${(e.loop === 0 ? ["zu wenig", "passend"] : ["zu wenig", "passend", "zu viel"]).map(n => `<button data-tu="note" data-w="${n}" aria-pressed="${e.note === n}">${n}</button>`).join("")}</div>`;
}
const taste = ohneKomma => `<div class="tasten">${["1", "2", "3", "4", "5", "6", "7", "8", "9", ",", "0", "weg"].map(t => t === "," && ohneKomma ? "<span></span>" : `<button data-tu="taste" data-w="${t}" class="${t === "weg" || t === "," ? "neben-taste" : ""}" ${t === "weg" ? 'aria-label="Löschen"' : ""}>${t === "weg" ? icon("zurueck", 26) : t}</button>`).join("")}</div>`;
const mitKh = s => s.art === "Mahlzeit" || s.art === "Nur Essen", mitDosis = s => s.art === "Mahlzeit" || s.art === "Korrektur";
const istVerz = s => mitDosis(s) && s.verz, basalNeu = s => s.pumpe && s.pumpe !== "Pausiert";
const schritt05 = n => Math.abs(n * 20 - Math.round(n * 20)) < 1e-6, halbe = n => Math.abs(n * 2 - Math.round(n * 2)) < 1e-6;
function fehlt(s) {
  if (s.art === "Pumpe") { if (!s.pumpe) return "was du umgestellt hast"; if (!basalNeu(s)) return ""; const f = []; if (s.rate === "" || (!lies(s.rate) && (s.prozent || s.pumpe === "Mehr"))) f.push(s.prozent ? "wie viel Prozent" : "die neue Basalrate"); if (!lies(s.dauer)) f.push("die Dauer"); return f.join(" und "); }
  const f = []; if (mitKh(s) && !lies(s.kh)) f.push("Kohlenhydrate"); if (mitDosis(s) && !lies(s.dosis)) f.push("deine Dosis"); if (istVerz(s) && !eintrag(s.aendern)?.abbruch) { if (!lies(s.spaeter)) f.push("Davon später"); if (!lies(s.std)) f.push("Verteilt über"); } return f.join(" und ") + (mitDosis(s) && !lies(s.dosis) && mitKh(s) && lies(s.kh) && (s.dosis !== "" || faellt() || ohneSensor() || zuTief(s)) ? ". Ohne Insulin? Dann oben „Nur Essen“" : s.art === "Mahlzeit" && !lies(s.kh) && lies(s.dosis) ? ". Nur Insulin? Dann oben „Korrektur“" : "");
}
// Sperrt: Das kann die Pumpe oder Loop gar nicht
function falsch(s) {
  if (s.art === "Pumpe") {
    const r = lies(s.rate), d = lies(s.dauer);
    if (basalNeu(s) && s.prozent && r > (s.pumpe === "Mehr" ? 95 : 100)) return `${s.pumpe} als ${s.pumpe === "Mehr" ? 95 : 100} % geht an der Pumpe nicht.`.replace(/^Weniger als/, "Mehr als");
    if (basalNeu(s) && s.prozent && r % 5) return "Prozent geht an der Pumpe nur in 5er-Schritten.";
    if (basalNeu(s) && !s.prozent && r > 30) return "Mehr als 30 IE/h geht an der Pumpe nicht. Fehlt ein Komma?";
    if (basalNeu(s) && !s.prozent && !schritt05(r)) return "Die Basalrate geht nur in 0,05er-Schritten.";
    if (keinBasal(s) && d > 12) return "Mehr als 12 Stunden geht nicht. Pause länger? Trag 12 Stunden ein, danach den Rest ab dort.";
    if (basalNeu(s) && d && (d > 12 || !halbe(d))) return "Die Dauer geht von 0,5 bis 12 Stunden, in halben Stunden." + (d > 12 ? "" : keinBasal(s) ? " War die Pause kürzer? Runde auf und tipp danach im Eintrag auf „Vorzeitig beendet“." : " Früher beendet? Nimm die eingestellte Dauer und tipp danach im Eintrag auf „Vorzeitig beendet“.");
    const von = JETZT - s.vor, bis = basalNeu(s) ? von + d * 60 : Infinity, stoert = pumpen().find(e => (abs(e) > von ? abs(e) < bis - FAST : e !== loestAb(von) && ende(e) > von + FAST));      // bis 4 Minuten: `ende` kürzt die frühere auf den Beginn der späteren
    if (stoert && (d || !basalNeu(s))) return `Überschneidet sich mit: ${name(stoert)}, ${ende(stoert) === Infinity ? spanne(stoert) : vonBis(abs(stoert), ende(stoert))}.${abs(stoert) <= von ? endeFalsch(stoert) : basalNeu(s) ? " Stimmt beides? Lösch zuerst die spätere, dann trag beide der Reihe nach ein." : " Eine frühere Pause trägst du als „Weniger Basal“ um 100 % (0 IE/h) mit Dauer ein."}`;
    return "";
  }
  if (mitKh(s) && lies(s.kh) > 250) return "Mehr als 250 g nimmt Loop nicht an. Stimmt die Zahl? Dann trag 250 g ein und den Rest danach als „Nur Essen“.";
  if (mitDosis(s) && !schritt05(lies(s.dosis))) return "Die Dosis geht nur in 0,05er-Schritten.";
  if (istVerz(s) && lies(s.std) < 0) return "Der Bolus kann nicht nach dem Abbruch begonnen haben.";
  if (istVerz(s) && lies(s.dosis) && lies(s.spaeter) > lies(s.dosis)) return "Später kann nicht mehr sein als die ganze Dosis.";
  if (istVerz(s) && !schritt05(lies(s.spaeter))) return "Die Menge geht nur in 0,05er-Schritten.";
  if (istVerz(s) && eintrag(s.aendern)?.abbruch && lies(s.std) > 8) return "Zwischen Beginn und Abbruch lägen mehr als 8 Stunden. Stimmen beide Zeiten nicht, " + (neuGeht(eintrag(s.aendern)) ? "lösch den Eintrag und trag ihn neu ein." : ZU_ALT);
  if (istVerz(s) && lies(s.std) && (lies(s.std) > 8 || (!eintrag(s.aendern)?.abbruch && !halbe(lies(s.std))))) return "Die Dauer geht von 0,5 bis 8 Stunden, in halben Stunden." + (lies(s.std) < 8 ? " Früher abgebrochen? Trag ein, was geplant war, und tipp danach im Eintrag auf „Vorzeitig abgebrochen“." : "");
  return "";
}
// Warnt nur: ungewöhnlich, aber möglich
function warnung(s) {
  if (s.art === "Pumpe" && s.pumpe === "Mehr" && s.prozent) { const m = wertUm("Maximale Basalrate", JETZT - s.vor), v = JETZT - s.vor, d = lies(s.dauer) * 60, n = Math.max(basalUm(v), ...Array.from({ length: Math.ceil(d / 30) }, (_, i) => basalUm(Math.min(v + (i + 1) * 30, v + d - 1)))) * (1 + lies(s.rate) / 100); return n > m + 1e-9 ? `Das wären ${z(n, 2)} IE/h. Deine Pumpe gibt höchstens ${z(m, 2)} IE/h, so wird es auch gerechnet.` : ""; }
  if (s.art === "Pumpe") { if (!basalNeu(s) || s.prozent || s.rate === "") return ""; const r = lies(s.rate), n = basalUm(JETZT - s.vor), m = wertUm("Maximale Basalrate", JETZT - s.vor); return r > m ? `Mehr als deine maximale Basalrate von ${z(m, 2)} IE/h. Fehlt ein Komma?` : s.pumpe === "Weniger" && r >= n ? `${z(r, 2)} ist nicht weniger als normal (${z(n, 2)}). Stimmt das?` : s.pumpe === "Mehr" && r && r <= n ? `${z(r, 2)} ist nicht mehr als normal (${z(n, 2)}). Stimmt das?` : ""; }
  if (mitDosis(s) && lies(s.dosis) > 30) return "Dein DASH gibt höchstens 30 IE auf einmal ab. Fehlt ein Komma?";
  if (mitDosis(s) && lies(s.dosis) > maxBolus()) return `${s.dosis} IE ist mehr als dein maximaler Bolus von ${z(maxBolus(), 0)} IE. Fehlt ein Komma?`;
  if (mitKh(s) && lies(s.kh) >= 100) return `${s.kh} g ist ungewöhnlich viel. Stimmt das?`; return "";
}
// Ein frischer Fingertest ersetzt den fehlenden Sensorwert
const ohneSensor = () => !W.sensor || istAlt() || zucker().zustand === "kein_sensor";
const fingerFrisch = t => fingerTests().find(e => t - abs(e) >= 0 && t - abs(e) <= 15);
const ohneWert = t => ohneSensor() && !fingerFrisch(t);
const ohneVergleich = s => s.vor > 15 || ohneWert(JETZT) || ["lernt", "unklar", "uhr_falsch"].some(IST);

const muster = k => `<span class="muster d-${k}${istDunkel() ? " dunkel" : ""}" aria-hidden="true"><b>122</b><svg viewBox="0 0 130 42" preserveAspectRatio="none"><rect y="10" width="130" height="22" fill="var(--band)"/>${k === "zitrone" ? [[4, 20], [16, 14], [28, 9], [40, 12], [52, 21], [64, 30], [76, 32], [88, 25], [100, 17], [112, 16], [125, 20]].map(q => `<circle cx="${q[0]}" cy="${q[1]}" r="3" fill="var(--text)"/>`).join("") : `<path d="M2 21C18 21 20 7 34 9S58 34 74 32 96 13 110 16 122 20 128 20" fill="none" stroke="var(--text)" stroke-width="${{ klar: 2.5, tagebuch: 1.3, kontrast: 4.5 }[k]}" stroke-linecap="round"/>`}</svg><span class="karte"><i style="width:88%;background:var(--du)"></i><i style="width:66%;background:var(--loop)"></i></span></span>`;
const punkt = (i, t) => `<li><span class="kreis">${icon(i, 23)}</span><span>${t}</span></li>`;
const teilbar = (n, s) => Math.abs(n / s - Math.round(n / s)) < 1e-6;
// Kleinster Wert, größter Wert, Schritt: Grenzen des DASH und von Loop 3.14.15
const GRENZEN = { "Basalrate": [0, 30, .05], "Kohlenhydrate zu Insulin": [2, 150, .1], "Korrekturfaktor": [10, 400, 1], "Korrekturbereich": [87, 180, 1], "Sicherheitsgrenze": [67, 110, 1], "Maximaler Bolus": [.05, 30, .05], "Maximale Basalrate": [.05, 30, .05] };
function grenze(n, zahlen) {
  const [a, b, s] = GRENZEN[n];
  return zahlen.some(x => x < a || x > b) ? `Möglich ist ${z(a, s < 1 ? 1 : 0)} bis ${z(b, s < 1 ? 1 : 0)} ${WDEF[n].e}.${s < 1 ? " Fehlt ein Komma?" : " Stimmt die Zahl?"}${WDEF[n].nurLoop ? " Steht sie so auf deinem Blatt, sag Kevin Bescheid." : ""}` : zahlen.some(x => !teilbar(x, s)) ? `Geht nur in Schritten von ${z(s)}.` : "";
}
// Passt zu einem anderen Wert nicht: nur Hinweis, sonst ließen sich zwei Werte nicht nacheinander ändern
function quer(n, zahlen) {
  const von = k => k === n ? zahlen : (W.werte[k] || []).map(x => lies(x[1])), rate = von("Basalrate"), hoch = von("Maximale Basalrate"), bereich = von("Korrekturbereich"), unten = von("Sicherheitsgrenze");
  if (n === "Maximaler Bolus" && zahlen.some(x => x >= 20)) return "Das ist viel für einen Bolus. Loop warnt ab 20 IE. Steht es so an deiner Pumpe, stimmt es.";
  if (/asalrate/.test(n) && rate.length && hoch.length && Math.max(...rate) > hoch[0]) return "Die Basalrate ist höher als die maximale Basalrate. Stimmt das?";
  if (/Korrekturbereich|Sicherheitsgrenze/.test(n) && bereich.length && unten.length && Math.min(...bereich) < unten[0]) return "Der Korrekturbereich liegt unter der Sicherheitsgrenze. Stimmt das?";
  return "";
}
const tagesbasal = zl => { const p = [...zl].sort((a, b) => a[0] - b[0]); return p.reduce((m, x, i) => m + lies(x[1]) * ((p[i + 1]?.[0] ?? 1440) - x[0]) / 60, 0); };
// „vorher“ ist, was direkt vor diesem Beginn galt, nicht das zuletzt Getippte. Hat sich dadurch nichts geändert, steht nichts da
const zuletzt = n => (a => { const vorher = a?.length && galt(a, W.werte[n], a.at(-1).bis - 1); return vorher && gleichWert(vorher) !== gleichWert(W.werte[n]) ? `<p class="leise">Zuletzt geändert: ${zeitVon(a.at(-1).bis)}, vorher ${wertText(n, vorher)}.</p>` : ""; })(W.werteAlt[n]);
function wertBlatt(s) {
  const d = WDEF[s.wert], erst = s.zurueck === "einrichten", i = +s.feld;
  const f = s.zeilen.some(x => x[1] === "" || (!lies(x[1]) && s.wert !== "Basalrate")) ? "die Zahl" : !erst && s.seit == null ? "seit wann es gilt" : "";
  const zwei = d.art === "bereich", starts = zwei ? paare(s.zeilen).map(q => q[0][0]) : s.zeilen.map(x => x[0]), doppelt = new Set(starts).size < starts.length, verkehrt = zwei && paare(s.zeilen).some(q => lies(q[1][1]) && lies(q[0][1]) > lies(q[1][1])), summe = s.wert === "Basalrate" && s.zeilen.every(x => x[1] !== "") ? tagesbasal(s.zeilen) : null;
  const zahlen = s.zeilen.map(x => x[1]).filter(Boolean).map(lies), w = doppelt ? "Zwei Zeilen haben dieselbe Uhrzeit." : verkehrt ? "Der erste Wert muss der kleinere sein." : grenze(s.wert, zahlen);
  const tipp = d.e === "g" && s.zeilen.some(x => lies(x[1]) && lies(x[1]) < 4) ? "Weniger als 4 g ist ungewöhnlich. Gefragt ist: 1 IE reicht für wie viel Gramm?" : quer(s.wert, zahlen);
  return blattHuelle(s.wert, zurueck, `<p class="leise" style="margin-bottom:10px">${d.c.replace(/^./, c => c.toUpperCase())}${d.c.startsWith("1 IE") ? " …" : "."}${s.wert !== "Basalrate" ? "" : erst ? " Dort im Menü unter „Basalratenprofile“. <b>Nur anschauen:</b> Bei „Bearbeiten“ stoppt die Pumpe das Insulin und startet nicht von selbst wieder." : " Beim Bearbeiten stoppt die Pumpe das Insulin. <b>Tipp dort danach auf „Insulinabgabe fortsetzen“,</b> von selbst startet sie nicht."}</p>${!w && tipp ? `<p class="warn" role="status">${tipp}</p>` : ""}<div class="liste" style="margin-bottom:10px">${s.zeilen.map((x, n) => feldZeile(String(n), zwei ? (n % 2 ? "bis" : s.zeilen.length > 2 ? `ab ${uhrzeit(x[0])} von` : "von") : d.art === "einfach" ? s.wert : `ab ${uhrzeit(x[0])}`, d.e, x[1], i === n)).join("")}${erst ? "" : `<button class="reihe-knopf" data-tu="zeit" data-w="wert"><span>${d.nurLoop ? "Gilt seit" : "Gilt an der Pumpe seit"}</span><b class="pfeil">${s.seit == null ? "wählen" : zeitText(s.seit)}</b></button>`}</div>
    ${d.art !== "einfach" && uhrDiff(JETZT) ? `<p class="leise" style="margin-bottom:10px">${uhrDiff(JETZT)} Die Uhrzeiten in den Zeilen sind die von der Pumpe.</p>` : ""}${summe == null ? "" : `<p class="leise" style="margin-bottom:10px">Zusammen ${z(summe)} IE am Tag. Vergleiche mit deiner Pumpe.</p>`}${d.art !== "einfach" ? `<div class="zeilenknoepfe">${i > (zwei ? 1 : 0) ? `<button data-tu="ab" data-w="-30" aria-label="Beginn 30 Minuten früher">− 30 min</button><button data-tu="ab" data-w="30" aria-label="Beginn 30 Minuten später">+ 30 min</button><button data-tu="zeileweg">Zeile weg</button></div><div class="zeilenknoepfe">` : ""}<button data-tu="zeileneu">Uhrzeit hinzufügen</button></div>` : ""}${erst ? "" : `<p class="leise">${d.nurLoop ? "Nur für Loop. An der Pumpe änderst du dafür nichts." : "Zuerst an der Pumpe umstellen, dann hier."} Der alte Wert bleibt mit Datum gespeichert.</p>${zuletzt(s.wert)}`}`,
    aktion(`${w ? `<p class="warn" role="status" style="margin-bottom:8px">${w}</p>` : offenZeile(f)}<button class="haupt neutral" data-tu="wertspeichern" ${f || w ? "disabled" : ""}>${erst ? "Übernehmen" : "Speichern"}</button>`, false) + taste(d.e === "mg/dL"));
}
// Weiter zurück geht die Uhrzeit nicht. Ohne diesen Satz bliebe sie still stehen, und die falsche Zeit käme in die Datei
const amRand = s => s.vor < s.max ? "" : " Länger her? " + (s.zeitVon === "finger" ? "Dann lass ihn weg, Loop braucht ihn nicht mehr." : s.zeitVon === "notiz" ? "Schreib dazu, wann es war." : s.aendern ? "Dann schreib Kevin eine Notiz." : s.art === "Pumpe" && s.pumpe === "Pausiert" ? "Nimm diese Zeit und schreib Kevin eine Notiz dazu." : "Dann trag es nicht ein und schreib Kevin eine Notiz.");
function blatt(s) {
  if (s.blatt === "einrichten") {
    const i = s.schritt, leiste = `<div class="schrittanzeige" role="img" aria-label="Schritt ${i} von 4">${[1, 2, 3, 4].map(n => `<i class="${n <= i ? "an" : ""}"></i>`).join("")}</div>`, wf = werteFehlen();
    const teile = {
      1: ["Willkommen", `<p class="satz" style="margin-top:0">Diese App schaut nur zu.</p><ul class="punkte">${punkt("pumpe", "Sie gibt <b>kein Insulin</b> ab und steuert deine Pumpe nicht.")}${punkt("stift", "Du behandelst dich wie immer nach deinem Arztplan und trägst ein, was du gemacht hast. Bei Unterzucker hat das Eintragen Zeit.")}${punkt("heute", "Nach jeder Dosis siehst du, was das Rechenprogramm Loop vorgeschlagen hätte, und sagst, ob das gepasst hätte. <b>Dosiere nie nach Loops Zahl.</b>")}${punkt("person", "Kevin sieht nichts live und sagt dir keine Dosis. Geht die App nicht: Kevin. Bei Zuckerproblemen: dein Diabetesteam, im Notfall die 144.")}</ul>`, "Verstanden", ""],
      2: ["Dein Insulin", `<p style="margin-bottom:12px">Welches Insulin ist in deiner Pumpe?</p>${insulinListe(s.insulin)}<p class="leise">Steht auf der Ampulle. Loop, das Rechenprogramm in dieser App, muss es wissen, weil manche Sorten schneller wirken.</p>`, "Weiter", !s.insulin || s.insulin.startsWith("Meins") ? "dein Insulin" : ""],
      3: ["Deine Werte", `<p style="margin-bottom:12px">Übertrage sie vom Blatt deines Diabetesteams. <b>An der Pumpe nur anschauen, nicht auf „Bearbeiten“ tippen.</b> Sonst stoppt sie das Insulin und startet nicht von selbst wieder.</p>${werteListe(true)}`, "Alles verglichen", wf.length ? wf.length === 1 ? wf[0] : `${wf.length} Werte` : ""],
      4: ["Sensor verbinden", `<h4>Gleich bitte erlauben</h4><div class="liste">${[["Bluetooth", "Ohne Bluetooth bekommt die App keine Zuckerwerte."], ["Mitteilungen", "Damit die App sich meldet, wenn Werte fehlen."]].map(infozeile).join("")}</div><h4>In den iPhone-Einstellungen prüfen</h4><div class="liste">${EINMAL.map(infozeile).join("")}</div><p class="hinweis mit knapp">${icon("info", 22)}<span><b>Wisch die App nicht nach oben weg,</b> sonst zeichnet sie nichts auf. Behalte die Dexcom-App: Deine Alarme kommen weiter von ihr und der Pumpe.</span></p>`, "Verbinden", ""]
    }[i];
    return blattHuelle(teile[0], i > 1 ? `<button data-tu="schrittzurueck">Zurück</button>` : "", leiste + teile[1], aktion(`${offenZeile(teile[3])}<button class="haupt neutral" data-tu="schritt" ${teile[3] ? "disabled" : ""}>${teile[2]}</button>`));
  }
  if (s.blatt === "verbinden") return blattHuelle(W.sensor ? "Sensor suchen" : "Sensor verbinden", `<button data-tu="fertig">${s.nichtda ? "Später" : "Schließen"}</button>`, zucker().zustand === "waermt" ? `<div class="liste">${geraet("sensor", "Dexcom G7", "Neuer Sensor wärmt auf")}</div><p>Er ist verbunden, der erste Wert kommt ${zucker().erster == null ? "bald" : "gegen " + uhrHier(zucker().erster)}. Du musst nichts tun. Miss bis dahin am Finger.</p>` : s.nichtda ? `<div class="liste">${geraet("sensor", "Dexcom G7", "Kein Sensor gefunden")}</div><p>${IST("bluetooth_aus") ? "Bluetooth ist aus. Schalte es ein, dann sucht die App von selbst weiter." : IST("bluetooth_verboten") ? "Loop Test darf Bluetooth nicht benutzen. Erlaube es in den iPhone-Einstellungen (Apps, Loop Test)." : "Prüf, ob die Dexcom-App Werte zeigt und ob Bluetooth für Loop Test erlaubt ist (Einstellungen, Apps, Loop Test)."}</p>${IST("bluetooth_aus") || IST("bluetooth_verboten") ? "" : `<p class="leise">Gerade gewechselt? Ein neuer Sensor braucht rund 30 Minuten bis zum ersten Wert, der 15-Tage-Sensor rund eine Stunde.</p>`}` : `<div class="liste">${geraet("sensor", "Dexcom G7", s.suche ? "Wird gesucht, das kann bis zu 15 Minuten dauern. Du musst nicht warten, die Suche läuft weiter." : "Läuft in der Dexcom-App auf diesem iPhone")}</div><p>Beim nächsten Wechsel startest du den neuen Sensor wie immer in der Dexcom-App. Meist findet diese App ihn von selbst. Kommt nach einer Stunde kein Wert, tippe in den Einstellungen auf „Dexcom G7“ und dann auf „Neu suchen“.</p>`, aktion(`<button class="haupt neutral" data-tu="suchen" ${s.suche ? "disabled" : ""}>${s.suche ? "Suche läuft" : s.nichtda ? "Nochmal suchen" : W.sensor ? "Neu suchen" : "Verbinden"}</button>`));
  if (s.blatt === "werteblatt") return blattHuelle("Deine Werte", zurueck, werteListe());
  if (s.blatt === "tipps") return blattHuelle("Damit nichts fehlt", zurueck, `<h4>Einmal einstellen</h4><div class="liste">${EINMAL.map(infozeile).join("")}${iphoneKnopf}</div><h4>Immer</h4><div class="liste">${[["App nicht nach oben wegwischen", "Sonst zeichnet sie nichts mehr auf."], ["iPhone neu gestartet", "Entsperren und die App einmal öffnen."], ["Im Flugzeug", "Bluetooth an lassen."], ["Krank", "Weiter eintragen und den Tag im Verlauf markieren."]].map(infozeile).join("")}</div><h4>Wenn etwas anders war</h4><div class="liste">${[["Vergessen einzutragen", "Geht bis 24 Stunden zurück. Wähl beim Eintragen die Uhrzeit von damals."], ["Weniger gegessen", "Öffne den Eintrag, tipp auf „Eintrag ändern“ und berichtige die Gramm."], ["Später noch Insulin dazu abgegeben", "Trag nur das Insulin ein, als „Korrektur“. Das Essen steht schon da."], ["Pumpe und Pen benutzt", "Trag jeden Teil einzeln ein, den zweiten als „Korrektur“."], ["Pumpe und Pen verwechselt", "Lösch den Eintrag und trag ihn neu ein."], ["Jemand anderes hat dir Insulin gegeben", "Trag es genauso ein, mit der Uhrzeit von damals. Weißt du die Menge nicht, schreib Kevin eine Notiz."]].map(infozeile).join("")}</div><h4>Vorher bei Kevin melden</h4><div class="liste">${[["Neues iPhone", "Vorher Daten senden und Kevin fragen."], ["Länger ohne Pumpe", "Test pausieren, den Tag im Verlauf markieren und Kevin Bescheid geben. Danach die ersten zwei Tage im Verlauf markieren. Nach Langzeitinsulin sagt dir dein Diabetesteam, wie viele Tage es sind."], ["Anderes Insulin im Pen", "Test pausieren, den Tag im Verlauf markieren und Kevin Bescheid geben. Danach die ersten zwei Tage im Verlauf markieren. Nach Langzeitinsulin sagt dir dein Diabetesteam, wie viele Tage es sind."]].map(infozeile).join("")}</div>`);
  if (s.blatt === "aussehen") return blattHuelle("Aussehen", schliessen("Zurück"), `<div class="wahl" role="group" aria-label="Hell oder dunkel" style="margin-bottom:8px">${[["auto", "Automatisch"], ["hell", "Hell"], ["dunkel", "Dunkel"]].map(([k, t]) => `<button data-tu="modus" data-w="${k}" aria-pressed="${A.modus === k}">${t}</button>`).join("")}</div><p class="leise" style="margin-bottom:18px">Automatisch richtet sich nach deinem iPhone.</p><div class="muster-reihe" style="--ring:var(--text)">${Object.entries(DESIGNS).map(([k, t]) => `<button data-tu="design" data-w="${k}" aria-pressed="${A.design === k}">${muster(k)}<span>${A.design === k ? icon("haken", 18) : ""}${t}</span></button>`).join("")}</div><button class="bildwahl" data-tu="bildwahl"><span class="vorschau ${A.bild ? "voll" : ""}">${A.bild ? "" : icon("foto", 28)}</span><span><b>${A.bild ? "Anderes Foto wählen" : "Eigenes Foto als Hintergrund"}</b><br><small class="leise">Bleibt auf deinem iPhone, geht nicht an Kevin.</small></span><span class="pfeil"></span></button>${A.bild ? `<div class="liste" style="margin:0 0 12px"><button class="reihe-knopf" data-tu="bildweg"><span>Foto entfernen</span></button></div>` : ""}<div class="liste" style="margin:12px 0 8px">${schalter("aussen", "Zucker außerhalb der App zeigen", A.aussen)}</div><p class="leise">Auf dem Sperrbildschirm und, wenn dein iPhone das kann, oben neben der Kamera. Dort sieht ihn jeder. Nach etwa 8 Stunden schaltet das iPhone die Anzeige ab. Öffne die App einmal, dann ist sie wieder da.</p><p class="leise" style="margin:14px 0 26px">Blau ist immer deine Dosis, Lila immer Loops Vorschlag.</p>`);
  if (s.blatt === "insulinblatt") return blattHuelle("Insulin", zurueck, `<p style="margin-bottom:12px">Welches Insulin ist jetzt in deiner Pumpe?</p>${insulinListe(s.insulinNeu || W.insulin)}`);
  if (s.blatt === "pumpenuhr") return blattHuelle("Uhr an der Pumpe", zurueck, `<p style="margin-bottom:12px">Zeigt deine Pumpe dieselbe Uhrzeit wie dein iPhone?</p><p class="leise" style="margin-bottom:12px">${UHR_AB} Ab 3 Minuten tipp auf „Nein, eine andere“ und wähl danach hier in der App die Uhrzeit, die deine Pumpe zeigt, auf 5 Minuten genau. ${UHR_NUR_APP}</p><div class="liste">${[["ja", "Ja, dieselbe", true], ["nein", "Nein, eine andere", false]].map(([w, t, g]) => `<button class="reihe-knopf" data-tu="pumpenuhr" data-w="${w}" aria-pressed="${pumpeGleich() === g}"><span>${t}</span>${pumpeGleich() === g ? icon("haken", 22) : ""}</button>`).join("")}</div><p class="leise">Loop braucht das, damit deine Werte zur richtigen Uhrzeit gelten. Ob du die Pumpe umstellst, besprichst du mit deinem Diabetesteam. ${UHR_STOPPT}</p>`);
  if (s.blatt === "wert") return wertBlatt(s);
  if (s.blatt === "zeit") {
    const t = JETZT - s.vor, tag = tagVon(t).replace(", ", ""), amPlan = s.ziel === "ende" && t >= ende(eintrag(s.id));      // am geplanten Ende wäre es nicht vorzeitig
    const kopfzeile = { eintrag: s.zeitVon === "eintragen" && istVerz(s) ? "Wann gestartet?" : "Wann war das?", ende: eintrag(s.id)?.art === "Pausiert" ? "Läuft wieder seit" : "Beendet um", abbruch: "Abgebrochen um", insulin: "Gewechselt um", wert: "Gilt seit", uhr: "Umgestellt um", andere: "Wie spät ist es an der Pumpe?", andereseit: "Seit wann ist das so?", notizende: "Wann war es zu Ende?" }[s.ziel || "eintrag"];
    return blattHuelle(kopfzeile, `<button data-tu="zeitzurueck">Abbrechen</button>`, `<div class="zeitwahl"><button data-tu="vor" data-w="+60" aria-label="1 Stunde früher, jetzt ${tag ? tag + " " : ""}${uhr(t)}">−1 h</button><button data-tu="vor" data-w="+5" aria-label="5 Minuten früher, jetzt ${tag ? tag + " " : ""}${uhr(t)}">−5</button><b>${tag ? `<small>${tag}</small>` : ""}${uhr(t)}</b><button data-tu="vor" data-w="-5" aria-label="5 Minuten später, jetzt ${tag ? tag + " " : ""}${uhr(t)}">+5</button><button data-tu="vor" data-w="-60" aria-label="1 Stunde später, jetzt ${tag ? tag + " " : ""}${uhr(t)}">+1 h</button></div>${["wert", "insulin", "uhr", "andereseit"].includes(s.ziel) || ["notizende", "ende"].includes(s.ziel) && s.max > 1440 ? `<div class="wahl"><button data-tu="vor" data-w="+1440">−1 Tag</button><button data-tu="vor" data-w="-1440">+1 Tag</button>${["notizende", "ende"].includes(s.ziel) ? "" : `<button data-tu="vor" data-w="${JETZT - TESTBEGINN}">Testbeginn</button>`}</div>` : ""}${s.max >= 60 && !s.vmin && !s.aendern && !(s.notizid && s.ziel === "eintrag") ? `<div class="wahl">${[[0, "Jetzt"], [15, "vor 15 Min."], [30, "vor 30 Min."], [60, "vor 1 h"]].map(([m, t]) => `<button data-tu="vor" data-w="${m}" aria-pressed="${s.vor === m}">${t}</button>`).join("")}</div>` : ""}${(s.ziel || "eintrag") === "eintrag" ? `<p class="leise">${s.aendern || s.notizid ? (s.max === 1440 ? "Bis 24 Stunden zurück." : "Bis 6 Stunden vor der alten Uhrzeit.") : s.zeitVon === "finger" ? "Bis 6 Stunden zurück." : s.zeitVon === "notiz" || s.art === "Pumpe" || s.art === "Nur Essen" ? "Bis 24 Stunden zurück." : "Bis 24 Stunden zurück. Liegt es mehr als 15 Minuten zurück, wird es gespeichert, aber nicht mit Loop verglichen."}${amRand(s)}</p>` : ""}${s.ziel === "andere" ? `<p class="leise">Wähl hier nur aus, was deine Pumpe gerade zeigt, auf 5 Minuten genau. ${UHR_NUR_APP}</p>` : s.ziel === "andereseit" ? '<p class="leise">Hast du die Pumpe umgestellt, wähl die Zeit, zu der du es gemacht hast. War es nie anders, nimm „Testbeginn“.</p>' : ""}${["uhr", "andereseit"].includes(s.ziel) ? '<p class="leise">Hier zählt die Uhrzeit vom iPhone.</p>' : s.ziel !== "andere" && s.zeitVon !== "finger" && (s.zeitVon !== "notiz" || s.notizart === "pod") && uhrAnders(t) ? `<p class="leise">${uhrAnders(t)}</p>` : ""}`, aktion(`${s.ziel === "andere" && !s.vor ? offenZeile("die Uhrzeit der Pumpe") : amPlan ? sperrt(`${UmVon(t)} war es sowieso zu Ende. Wähl die richtige Zeit.`) : ""}<button class="haupt neutral" data-tu="zeitok" ${s.ziel === "andere" && !s.vor || amPlan ? "disabled" : ""}>Übernehmen</button>`));
  }
  if (s.blatt === "abbruch") {
    const e = eintrag(s.id), m = lies(s.menge), amEnde = m && m < plan(e)[0] - 1e-9 && JETZT - s.abVor >= abs(e) + plan(e)[2] * 60 - .5, w = m > plan(e)[0] ? `Mehr als die geplanten ${z(plan(e)[0])} IE geht nicht.` : !schritt05(m) ? "Die Menge geht nur in 0,05er-Schritten." : "", u = ursache(abs(e), Math.min((JETZT - s.abVor - abs(e)) / 60, plan(e)[2] + FAST / 60), e.id, true), tipp = w || !m || amEnde ? w : u ? `${u.art === "umstellen" ? `Seit ${zeitVon(u.um)} ${u.was}. Hast du dafür das Insulin unterbrochen,` : `${UmVon(u.um)} ${u.art === "neuerpod" ? "hast du den Pod gewechselt. Damit" : u.art === "nullverz" ? "steht deine Basalrate auf 0. War die Pumpe da pausiert," : u.x.typ === "Pumpe" ? "ist die Pumpe als pausiert notiert. Damit" : "begann schon der nächste verzögerte Bolus. Damit"}`} war dieser hier schon da abgebrochen. Stimmt die Uhrzeit?` : mengePasst(plan(e), abs(e), JETZT - s.abVor, m);
    return blattHuelle("Vorzeitig abgebrochen", zurueck, `<p style="margin-bottom:12px">Geplant: ${verzText(...plan(e))}.</p>${tipp ? `<p class="warn" role="status">${tipp}</p>` : ""}<div class="liste"><button class="reihe-knopf" data-tu="zeit" data-w="abbruch"><span>Abgebrochen um</span><b class="pfeil">${zeitVon(JETZT - s.abVor)}</b></button>${feldZeile("menge", "Insgesamt abgegeben" + klein("steht im Speicher der Pumpe"), "IE", s.menge, true, true)}</div>`, aktion(`${/^0(,0{0,2})?$/.test(s.menge) ? sperrt(e.g ? "Kam gar nichts an? Dann zurück, „Eintrag ändern“ und „Nur Essen“." : "Kam gar nichts an? Dann zurück und „Eintrag löschen“.") : amEnde && !w ? sperrt(`${UmVon(JETZT - s.abVor)} wäre alles abgegeben gewesen. Tipp auf „Abgebrochen um“ und wähl die richtige Zeit.`) : offenZeile(m ? "" : "die Menge")}<button class="haupt neutral" data-tu="abbruchok" ${!m || w || amEnde ? "disabled" : ""}>Speichern</button>`, false) + taste());
  }
  if (s.blatt === "vergleich" || s.blatt === "eintrag") {
    const e = eintrag(s.id) || W.eintraege[0], neu = s.blatt === "vergleich";
    const oben = `<p class="gesichert">${icon("haken", 22)}Gespeichert: ${e.du ? z(e.du) + " IE" : name(e)} ${umVon(abs(e))}</p>`;
    const mitte = e.typ === "Pumpe" ? `<p class="satz" style="margin-top:0">${name(e)}</p><p>${spanne(e)}, von dir notiert. Diese App steuert deine Pumpe nicht.</p>${hinweise(e).map(h => `<p>${h}</p>`).join("")}` : ohneDosis(e) ? `<p class="satz" style="margin-top:0">${name(e)}</p><p>${noteText(e)}</p>` : vergleich(e, neu ? s.offen : true) + (neu ? urteil(e, true).split(/(?=<p style="font-weight:600">Dein)/)[0].replace(NICHTS(e), "") : urteil(e));
    const [urteilText, notenTeil] = e.typ === "Pumpe" || ohneDosis(e) ? ["", ""] : urteil(e).split(/(?=<p style="font-weight:600">Dein)/);
    const unten = neu ? aktion(`${notenTeil || ""}<button class="haupt ${offenNote(e) ? "ruhig" : "neutral"}" data-tu="fertig">${offenNote(e) ? "Später bewerten" : "Fertig"}</button>`) : "";
    return blattHuelle(neu ? hatZahl(e) ? "Vergleich" : "Gespeichert" : "Eintrag", neu ? "" : schliessen("Schließen"), (neu ? oben + (e.loop == null ? "" : NICHTS(e)) : `<p class="leise" style="margin-bottom:12px">${tagTitel(tagNr(abs(e)))}, ${uhr(abs(e))}${e.g ? `, ${e.g} g` : ""}</p>`) + mitte + (neu ? "" : `<div class="liste" style="margin-top:20px">${e.verz ? `<button data-tu="abbruch">${e.abbruch ? "Abbruch berichtigen" : "Vorzeitig abgebrochen"}</button>` : ""}${beendbar(e) ? `<button data-tu="laeuft" data-w="${e.id}">Vorzeitig beendet</button>` : ""}${hatAendern(e) ? `<button data-tu="aendern">Eintrag ändern</button>` : ""}<button class="rot" data-tu="loeschen">Eintrag löschen</button></div>${e.typ === "Pumpe" || (e.typ === "Zucker" && neuGeht(e) && (Z().weg || Z().rat)) ? `<p class="leise">${neuGeht(e) ? "Vertippt? Lösch den Eintrag und trag ihn neu ein." : "Neu eintragen geht nur bis 24 Stunden zurück. Stimmt etwas nicht, schreib Kevin eine Notiz."}</p>` : ""}`), unten, notizKnopf);
  }
  if (s.blatt === "essen") {
    const m = s.art === "Mahlzeit", zeig = s.essvor === 0 ? "mit der Dosis" : essZeit(s.essvor);
    return blattHuelle("Essen", `<button data-tu="essenzurueck">Abbrechen</button>`, `${m ? `<h4>Wann isst du?</h4><div class="zeitwahl zwei"><button data-tu="essvor" data-w="-5" aria-label="5 Minuten früher, jetzt ${zeig}">−5</button><b style="font-size:calc(19*var(--p))">${zeig}</b><button data-tu="essvor" data-w="5" aria-label="5 Minuten später, jetzt ${zeig}">+5</button></div>${Math.abs(s.essvor) < 60 ? "" : `<p class="leise">${s.essvor < 0 ? "Länger her?" : "Erst später gegessen?"} ${s.aendern ? "Dann geh zurück, tipp oben auf „Korrektur“, speicher das und trag das Essen danach als „Nur Essen“ mit seiner Uhrzeit ein." : s.essvor < 0 ? "Dann trag zuerst das Essen als „Nur Essen“ mit seiner Uhrzeit ein und danach die Dosis als „Korrektur“." : "Dann trag die Dosis als „Korrektur“ ein und das Essen danach als „Nur Essen“ mit seiner Uhrzeit."}</p>`}` : ""}${s.aendern ? "" : `<h4>Lieblingsessen</h4><div class="liste">${W.fav.map(f => `<button class="reihe-knopf" data-tu="favnehmen" data-w="${f.id}"><span>${esc(f.n)}</span><b>${f.g} g, ${TEMPO[f.t][0]}</b></button>`).join("")}<button class="reihe-knopf" data-tu="favneu"><span>Neues anlegen</span><b class="pfeil"></b></button>${W.fav.length ? `<button class="reihe-knopf" data-tu="favliste"><span>Ändern oder löschen</span><b class="pfeil"></b></button>` : ""}</div>`}
      <h4>Wie schnell wirkt es?</h4><div class="liste">${Object.entries(TEMPO).map(([k, t]) => `<button class="reihe-knopf" data-tu="tempo" data-w="${k}" aria-pressed="${s.tempo === k}"><span>${t[0]}${klein(t[1])}</span>${s.tempo === k ? icon("haken", 22) : ""}</button>`).join("")}</div>`, aktion(`<button class="haupt neutral" data-tu="essenok">Übernehmen</button>`));
  }
  if (s.blatt === "favliste") return blattHuelle("Lieblingsessen", `<button data-tu="zuessen">Zurück</button>`, `<div class="liste">${W.fav.map(f => `<button class="reihe-knopf" data-tu="favoeffne" data-w="${f.id}"><span>${esc(f.n)}</span><b class="pfeil">${f.g} g</b></button>`).join("")}</div>`);
  if (s.blatt === "fav") {
    const [offen, zu] = favOffen(s);
    return blattHuelle(s.favid ? "Lieblingsessen ändern" : "Neues Lieblingsessen", `<button data-tu="zuessen">Zurück</button>`, `<div class="liste" style="margin-bottom:10px"><label class="namensfeld"><small class="leise">Name</small><input type="text" maxlength="24" data-eingabe="favname" value="${esc(s.favname)}" placeholder="zum Beispiel Müsli" autocomplete="off"></label>${feldZeile("favg", "Kohlenhydrate", "g", s.favg, true)}</div><h4>Wie schnell wirkt es?</h4><div class="wahl">${Object.entries(TEMPO).map(([k, t]) => `<button data-tu="favtempo" data-w="${k}" aria-pressed="${s.favt === k}">${t[0]}</button>`).join("")}</div>${s.favid ? `<div class="liste" style="margin-top:18px"><button class="reihe-knopf rot" data-tu="favweg"><span>Lieblingsessen löschen</span></button></div>` : ""}`,
      aktion(`<div data-offen>${offen}</div><button class="haupt neutral" data-tu="favok" ${zu ? "disabled" : ""}>Speichern</button>`, false) + taste(true));
  }
  if (s.blatt === "finger") {
    const w = lies(s.finger), daneben = w && (w < 10 || w > 600) ? "Möglich ist 10 bis 600 mg/dL. Stimmt die Zahl?" : "";
    return blattHuelle("Fingertest", schliessen("Abbrechen"), `${daneben ? `<p class="warn" role="status">${daneben}</p>` : ""}${w && !daneben && w < 70 ? `<p class="warn" role="status">Das ist tief. Mach zuerst, was in deinem Arztplan steht. Eintragen kannst du später.</p>` : ""}<div class="liste">${feldZeile("finger", "Zucker", "mg/dL", s.finger, true)}<button class="reihe-knopf" data-tu="zeit" data-w="eintrag"><span>Gemessen</span><b class="pfeil">${zeitText(s.vor)}</b></button></div><p class="leise">Bis 15 Minuten nach dem Messen vergleicht Loop damit deine Dosis, wenn der Sensor nichts liefert.</p>`, aktion(`${offenZeile(w ? "" : "der Zuckerwert")}<button class="haupt neutral" data-tu="fingerok" ${!w || daneben ? "disabled" : ""}>Wert eintragen</button>`, false) + taste(true));
  }
  if (s.blatt === "notiz") {
    // Das Textfeld steht zuerst: Ohne Auswahl geht es so schnell wie immer, auch auf einem kleinen iPhone
    const n = W.notizen.find(n => n.id === s.notizid), art = s.notizart, ende = notizEnde(s), offen = notizOffen(s), wann = notizWann(s);
    return blattHuelle(n ? "Notiz ändern" : "Notiz an Kevin", schliessen("Abbrechen"), `<p class="hinweis mit knapp">${icon("info", 22)}<span><b>Kevin liest das erst, wenn du die Daten schickst.</b> Bei Unterzucker oder Pumpenproblem: dein Arztplan, im Notfall die 144.</span></p>
      <textarea data-eingabe="notiztext" maxlength="1000" aria-label="Deine Notiz" placeholder="${art === "eigene" ? "Was war es?" : art ? "Willst du etwas dazu schreiben? Muss nicht sein." : "Was ist komisch? Schreib es so, wie du es sagen würdest. Zum Beispiel: Die Kurve war heute früh weg."}">\n${esc(s.notiztext)}</textarea>
      <p class="leise">Hilft bei der Auswertung. Loop rechnet nicht damit.</p><div class="arten" role="group" aria-label="Was war los?">${Object.entries(ARTEN).filter(([k]) => k === art || !W.artenWeg.includes(k)).map(([k, t]) => `<button data-tu="notizart" data-w="${k}" aria-pressed="${k === art}">${t}</button>`).join("")}</div>${art === "schwer" ? "<p>Wenn dir jemand beim Zucker helfen musste. Was du dann tust, steht in deinem Plan vom Diabetesteam.</p>" : art ? zaehltMit(art, JETZT - s.vor, ende ?? (art === "krank" ? JETZT : JETZT - s.vor)) : '<p class="leise">Ohne Auswahl ist es nur eine Nachricht an Kevin.</p>'}
      <div class="liste">${n && !art ? `<div class="zeile"><span>Aufgefallen</span><b>${zeitVon(abs(n))}</b></div>` : `<button class="reihe-knopf" data-tu="zeit" data-w="eintrag"><span>${mitEnde(art) ? "Beginn" : art ? "Uhrzeit" : "Aufgefallen"}</span><b class="pfeil">${wann}</b></button>`}${ende != null ? `<button class="reihe-knopf" data-tu="zeit" data-w="notizende"><span>Ende</span><b class="pfeil">${zeitVon(ende)}</b></button><button class="reihe-knopf" data-tu="notizendeweg"><span>Ende löschen</span></button>` : mitEnde(art) && s.vor >= 5 ? `<button class="reihe-knopf" data-tu="zeit" data-w="notizende"><span>Ende eintragen</span><b class="pfeil"></b></button>` : ""}<button class="reihe-knopf" data-tu="arten"><span>Auswahl anpassen</span><b class="pfeil"></b></button>${n ? `<button class="reihe-knopf rot" data-tu="notizweg"><span>Notiz löschen</span></button>` : ""}</div><p class="leise">${!art ? "Seite, Uhrzeit und Zucker kommen von selbst dazu." : `${mitEnde(art) && ende == null ? "Das Ende geht auch später: Öffne die Notiz dann unter „Daten“. " : ""}Schreibst du etwas dazu, kommen Seite und Zucker von selbst mit.`}</p>`,
      aktion(`<div data-offen>${notizZeile(s)}</div><button class="haupt neutral" data-tu="notizok" ${offen ? "disabled" : ""}>Speichern</button>`));
  }
  if (s.blatt === "arten") return blattHuelle("Auswahl anpassen", zurueck, `<p style="margin-bottom:12px">Was du ausschaltest, steht nicht mehr zur Wahl. Was du schon notiert hast, bleibt.</p><div class="liste">${Object.entries(ARTEN).filter(([k]) => k !== "eigene").map(([k, t]) => schalter("artzeigen", t, !W.artenWeg.includes(k), k)).join("")}</div><p class="leise">„Eigene“ ist immer da.</p>`);
  if (s.blatt === "wirkt") {
    const wirkt = WIRKT(), du = wirkt?.insulin, g = wirkt?.essen, heute = W.eintraege.filter(e => tagNr(abs(e)) === tagHeute()), su = x => heute.reduce((a, e) => a + (e[x] || 0), 0);
    // 25 Werte im Abstand von 15 Minuten. Nach einer Pause kann es unter null gehen, dann wandert die Nulllinie nach oben
    const bild = (werte, farbe) => { const oben = Math.max(0, ...(werte || [])), unten = Math.min(0, ...(werte || [])), y = v => oben - unten ? 78 - 66 * (v - unten) / (oben - unten) : 78, punkte = (werte || []).map((v, i) => `${i * 13.33} ${y(v)}`); return `<svg viewBox="0 0 320 96" aria-hidden="true" style="display:block;width:100%">${oben - unten ? `<path d="M0 ${y(0)}${punkte.map(p => "L" + p).join("")}L320 ${y(0)}Z" fill="var(--mulde)"/><path d="M${punkte.join("L")}" fill="none" stroke="${farbe}" stroke-width="3"/>` : ""}<line x1="0" x2="320" y1="${y(0)}" y2="${y(0)}" stroke="var(--linie)"/>${["jetzt", "2 h", "4 h", "6 h"].map((t, i) => `<text x="${[0, 107, 213, 320][i]}" y="94" text-anchor="${["start", "middle", "middle", "end"][i]}" style="font-size:calc(12.5*var(--k));fill:var(--leise)">${t}</text>`).join("")}</svg>`; };
    return blattHuelle("Wirkt noch", schliessen("Schließen"), `<p style="margin-bottom:12px"><b>Nur für den Test, nicht zum Dosieren.</b></p><div class="vergleich" style="margin-bottom:12px"><div class="zeile"><span>Insulin</span><b class="grosswert">${du == null ? "–" : z(du) + " IE"}</b></div>${bild(wirkt?.insulin_kurve, "var(--du)")}</div><div class="vergleich" style="margin-bottom:16px"><div class="zeile"><span>Essen</span><b class="grosswert">${g == null ? "–" : z(g, 0) + " g"}</b></div>${bild(wirkt?.essen_kurve, "var(--text)")}</div><h4>Von heute</h4><div class="liste"><div class="zeile"><span>Insulin (Bolus)</span><b>${z(su("du"))} IE</b></div><div class="zeile"><span>Essen</span><b>${z(su("g"), 0)} g</b></div></div><p class="leise">Gerechnet aus deinen Einträgen, immer mit 6 Stunden Insulinwirkung. Deine Pumpe rechnet anders, darum kann sie mehr oder weniger zeigen. Nach einer Pause kann die Zahl ins Minus gehen.</p>`);
  }
  if (s.blatt === "testende") {
    const st = TESTENDE(), li = (n, t, knopf) => `<li class="${st === n ? "jetzt" : st < n ? "spaeter" : ""}" ${st === n ? 'aria-current="step"' : ""}><i>${st > n ? icon("haken", 18) + '<span class="vorlesen">Erledigt: </span>' : n + 1}</i><div>${t}${st === n ? knopf || "" : ""}</div></li>`;
    return blattHuelle("Test beenden", schliessen("Schließen"), `<p style="margin-bottom:14px">Bitte in dieser Reihenfolge, damit nichts verloren geht.</p><ol class="schrittliste">${li(0, "<b>Letzte Datei senden</b>", `<button class="haupt neutral" data-tu="vorbereiten">Daten an Kevin senden</button>`)}${li(1, "<b>Auf Kevin warten</b><br>Er schreibt dir, ob er die Datei lesen kann. Bis dahin kannst du das hier schließen.", `<button class="haupt ruhig" data-tu="bestaetigt">Kevin hat bestätigt</button>`)}${li(2, "<b>App löschen</b><br>Halte das App-Symbol gedrückt und tippe auf „App entfernen“. Deine Pumpe und die Dexcom-App bleiben, wie sie sind.")}</ol>${st < 2 ? '<p class="hinweis">Lösch die App noch nicht. Sonst sind alle Daten weg, die Kevin nicht hat.</p>' : ""}`);
  }
  if (s.blatt === "meldungen") return blattHuelle("Meldungen", `<button data-tu="blattzurueck">Zurück</button>`, `<p style="margin-bottom:12px">Diese App meldet sich nur, wenn mit der Aufzeichnung etwas nicht stimmt:</p><div class="liste">${[["Keine Zuckerwerte", "nach 20 Minuten ohne neuen Wert"], ["Bluetooth ist aus oder nicht erlaubt", "sofort"], ["Uhr am iPhone stimmt nicht", "sofort"], ["Diese Version läuft bald ab", "ab 20 Tagen vorher"]].map(([a, b]) => `<div><b>${a}</b><br><small class="leise">${b}</small></div>`).join("")}</div><p class="hinweis mit knapp">${icon("info", 22)}<span><b>Alarme für zu tiefen oder hohen Zucker</b> kommen weiter nur aus der Dexcom-App. Ohne Bluetooth kommen auch dort keine.</span></p><div class="liste">${iphoneKnopf}</div><p class="leise">Benutzt du einen Fokus, zum Beispiel „Schlafen“, erlaube Loop Test auch dort. Bei jeder Meldung steht dabei, dass deine Pumpe nicht betroffen ist.</p>`);
  // Eintragen
  const p = s.art === "Pumpe", f = fehlt(s), x = falsch(s), w = x || warnung(s), n = p ? basalUm(JETZT - s.vor) : 0;
  const feld = (k, t, e) => feldZeile(k, t, e, s[k], s.feld === k, k === "dosis");
  const zeit = t => `<button class="reihe-knopf" data-tu="zeit" data-w="eintrag"><span>${t}</span><b class="pfeil">${zeitText(s.vor)}</b></button>`;
  const warn = w && !x ? `<p class="warn" role="status">${w}</p>` : "";
  const loopZeile = !mitDosis(s) || istVerz(s) || s.aendern ? "" : ohneVergleich(s) ? `<p class="leise">Diesmal ohne Vergleich mit Loop.</p>` : w ? "" : `<div class="verdeckt"><span class="loop" style="font-weight:600">Loops Vorschlag</span><div class="rinne"><span class="deckel"></span></div></div>`;
  const rumpf = p ? `<p style="margin-bottom:10px">An der Pumpe schon umgestellt:</p><div class="wahl">${["Pausiert", "Weniger", "Mehr"].map(x => `<button data-tu="pumpe" data-w="${x}" aria-pressed="${s.pumpe === x}">${x === "Pausiert" ? x : x + " Basal"}</button>`).join("")}</div>${warn}<div class="liste">${basalNeu(s) ? feld("rate", s.prozent ? `${s.pumpe} um` : "Neue Basalrate" + klein(`normal ${s.vor ? `um ${uhr(JETZT - s.vor)}` : "jetzt"} ${z(n, 2)}${s.pumpe === "Weniger" ? ", 0 ist möglich" : ""}`), s.prozent ? "%" : "IE/h") + feld("dauer", "Dauer", "h") : ""}${s.pumpe ? zeit("Beginn") : ""}${basalNeu(s) ? schalter("prozent", "In Prozent eingestellt", s.prozent) : ""}</div>${s.pumpe === "Pausiert" ? '<p class="leise">Wenn du „Insulinabgabe unterbrechen“ getippt hast oder der Pod kein Insulin mehr abgegeben hat, zum Beispiel nach einem Pod-Fehler. Ein normaler Podwechsel gehört nicht hierher, den kannst du mit „Notiz“ festhalten. Lief dabei Weniger, Mehr oder ein verzögerter Bolus, ist das abgebrochen: Tipp dort auf „Vorzeitig beendet“ oder „Vorzeitig abgebrochen“. Wenn sie wieder läuft, tippst du auf der Seite Heute auf „Läuft wieder“.</p>' : ""}`
    : `${warn}<div class="liste" style="margin-bottom:0">${!mitKh(s) ? "" : s.kh || s.aendern ? feld("kh", "Kohlenhydrate", "g") : `<div class="khzeile">${feld("kh", "Kohlenhydrate", "g")}<button class="favknopf" data-tu="essen"><span>Lieblingsessen</span></button></div>`}${mitDosis(s) && !eintrag(s.aendern)?.abbruch ? feld("dosis", "Deine Dosis" + klein(s.art === "Mahlzeit" ? "ganze Dosis, auch mit Korrektur" : "Essen kommt hier nicht dazu"), "IE") : ""}${zeit(istVerz(s) ? "Gestartet" : mitDosis(s) ? "Abgegeben" : "Gegessen")}${mitKh(s) ? `<button class="reihe-knopf" data-tu="essen"><span>Essen wirkt</span><b class="pfeil">${essText(s)}</b></button>` : ""}${mitDosis(s) && (eintrag(s.aendern)?.pen || eintrag(s.aendern)?.abbruch) ? "" : mitDosis(s) ? schalter("verz", "Teil verzögert abgegeben", s.verz) : schalter("hypo", "Gegen Unterzucker" + klein("Eintragen hat Zeit, das geht auch später."), s.hypo)}${istVerz(s) && !eintrag(s.aendern)?.abbruch ? feld("spaeter", "Davon später", "IE") + feld("std", "Verteilt über", "h") : ""}${loopZeile}</div>`;
  const tasten = p ? basalNeu(s) : mitKh(s) || !eintrag(s.aendern)?.abbruch;
  return blattHuelle(s.aendern ? "Eintrag ändern" : "Eintragen", schliessen("Abbrechen"), `<div class="wahl">${["Mahlzeit", "Korrektur", "Nur Essen", "Pumpe"].map(a => `<button data-tu="art" data-w="${a}" aria-pressed="${s.art === a}" ${s.aendern && a !== s.art && !(eintrag(s.aendern).typ === "Mahlzeit" && ["Mahlzeit", "Korrektur", "Nur Essen"].includes(a)) ? "disabled" : ""}>${a}</button>`).join("")}</div>${(e => { const t = !e || !neuGeht(e) ? "" : e.typ === "Nur Essen" && !s.hypo ? "Kam dazu später Insulin? Trag es extra als „Korrektur“ ein, das Essen bleibt hier stehen." : e.typ === "Korrektur" ? "Gehört Essen dazu? Dann lösch den Eintrag und trag ihn als „Mahlzeit“ neu ein." : ""; return t && `<p class="leise" style="margin-bottom:10px">${t}</p>`; })(eintrag(s.aendern))}${rumpf}`,
    aktion(`${x ? sperrt(x) : offenZeile(f)}<button class="haupt ${mitDosis(s) ? "" : "neutral"}" data-tu="fragen" ${f || x ? "disabled" : ""}>${s.aendern ? "Änderung speichern" : p ? "In der App notieren" : s.art === "Nur Essen" ? "Essen eintragen" : "Dosis eintragen"}</button>`, !tasten) + (tasten ? taste(s.feld === "kh" || (s.feld === "rate" && s.prozent)) : ""));
}
const frage = f => `<div class="schleier"></div><div class="frage" role="alertdialog" aria-label="Rückfrage"><h3>${f.titel}</h3>${f.neu ? `<p role="status"><b>${SATZ.geaendert}</b></p>` : ""}<p>${f.text}</p>${SENDET?.lange ? `<p class="leise" role="status">${SATZ.dauert}</p>` : ""}${f.ja ? `<button class="haupt ${f.stil || ""}" data-tu="ja">${f.ja}</button>` : ""}${f.ja2 ? `<button class="zweit" data-tu="ja" data-w="pen">${f.ja2}</button>` : ""}<button class="zweit" data-tu="nein">${f.nein}</button></div>`;
const teilen = s => {
  const [kopf, text, unten] = s.blatt === "laden" ? ["Datei wird vorbereitet", SATZ.dauert, '<div class="lauf"><i></i></div>']
    : s.blatt === "kaputt" ? ["Hat nicht geklappt", "Deine Daten sind noch da.", `<button class="haupt neutral" style="margin-top:16px" data-tu="vorbereiten">Nochmal versuchen</button>`]
    : TEILMENUE();
  return `<div class="schleier"></div><div class="teilen" role="dialog" aria-label="Teilen"><div class="zeile"><div><b>${kopf}</b><p class="leise">${text}</p></div><button data-tu="zu" style="min-height:44px">${s.blatt === "laden" ? "Abbrechen" : "Schließen"}</button></div>${unten}</div>`;
};
const fest = h => h.replace(/>([^<]+)</g, (m, t) => ">" + t.replace(/(\d) (IE\/h|IE|g|h|mg\/dL|%|Min\.|min|Uhr)(?![\wäöü])/g, "$1\u00a0$2") + "<");
// Das Bild besteht aus Teilen, die je für sich gemalt werden: „vor 3 Min.“ auf „Heute“ lässt das Blatt und die Rückfrage davor in Ruhe (Vertrag 4.3)
const TEILE = ["oben", "seite", "blatt", "meldung", "frage", "strich"];
const imTeilen = s => ["teilen", "laden", "kaputt"].includes(s.blatt);
const bildTeile = s => durchgang(() => bildTeileRoh(s));
const bildTeileRoh = s0 => {
  const s = SENDET?.lange && !s0.frage ? { ...s0, meldung: SATZ.dauert } : s0, draussen = AUSSEN(s);
  if (draussen) return { seite: fest(draussen) };
  const teile = {
    oben: STATUS() + test,
    seite: ansicht(s),
    blatt: imTeilen(s) ? teilen(s) : s.blatt ? blatt(s) : "",
    meldung: s.meldung ? `<div class="${s.blatt && !imTeilen(s) ? "meldezeile" : "fertig"}" role="status">${s.meldung}</div>` : "",
    frage: s.frage ? frage(s.frage) : "",
    strich: STRICH()
  };
  return Object.fromEntries(Object.entries(teile).map(([name, text]) => [name, fest(text)]));
};
// Dasselbe als ein Text, für die kleinen Bilder am PC und die Prüfungen
const telefon = s => {
  const teile = bildTeile(s);
  if (teile.blatt?.includes(MELDEPLATZ)) Object.assign(teile, { blatt: teile.blatt.replace(MELDEPLATZ, () => MELDEPLATZ + teile.meldung), meldung: "" });
  return TEILE.map(name => teile[name] || "").join("");
};

const T = document.getElementById("telefon");
const keinBasal = s => basalNeu(s) && (s.prozent ? s.pumpe === "Weniger" && lies(s.rate) === 100 : !lies(s.rate));      // 0 IE/h oder 100 % weniger: So lässt sich auch eine frühere Pause nachtragen
const rateText = s => s.prozent ? `${lies(s.rate)} % ${s.pumpe.toLowerCase()}` : `${z(lies(s.rate), 2)} IE/h`;
const verzLaeuft = v => W.eintraege.find(e => e.verz && !e.abbruch && abs(e) <= v && abs(e) + e.std * 60 > v && !abbrecher(abs(e), (v - abs(e)) / 60, e.id));
// Steht dasselbe Essen schon da? Innerhalb einer Stunde mit gleichen Gramm, bei einer Mahlzeit auch jedes „Nur Essen“. Bei einer neuen Mahlzeit mit gleichen Gramm bis 3 Stunden zurück, denn so lange spritzt man für ein Essen noch nach. Gegen Unterzucker zählt nie
const selbesEssen = (art, g, t, essvor, id) => { const weg = x => Math.abs(t + essvor - abs(x) - (x.essvor || 0)); return W.eintraege.filter(x => x.id !== id && x.g && !x.hypo && (x.g === g || art === "Mahlzeit" && x.typ === "Nur Essen") && weg(x) <= (id === undefined && art === "Mahlzeit" && x.g === g ? 180 : 60))
  .sort((a, b) => (b.g === g) - (a.g === g) || weg(a) - weg(b) || (b.du || 0) - (a.du || 0) || abs(b) - abs(a)); };      // passen mehrere: gleiche Gramm, dann das zeitlich nächste, erst bei Gleichstand mit Insulin. So zählt nicht, was sie zuletzt eingetippt hat
// Genannt wird das erste. Hat ein zweites genauso viele Gramm, stehen beide da, sonst sagt sie zum falschen ehrlich „Nein“, und das Essen zählt doppelt
const nenne = (l, g) => l.slice(0, l[1]?.g === g ? 2 : 1), warEs = l => l[1] ? "War es eines davon?" : "War es dasselbe Essen?";
const schonGegessen = ([x, y]) => { const was = e => `${e.g} g ${e.du ? `mit ${z(e.du)} IE` : "ohne Insulin"}`; return `<b>${UmVon(abs(x))} hast du schon ${was(x)} eingetragen${y ? ` und ${umVon(abs(y))} ${was(y)}` : ""}.</b>`; };
// Beim Ändern nur, wenn er dem anderen erst dadurch gleicht
const essenBeimAendern = (s, e) => { if (!mitKh(s) || s.art === "Nur Essen" && s.hypo) return ""; const g = lies(s.kh), davor = e.hypo ? [] : selbesEssen(e.typ, e.g, abs(e), e.essvor || 0, e.id), l = nenne(selbesEssen(s.art, g, JETZT - s.vor, s.art === "Mahlzeit" ? s.essvor : 0, e.id).filter(x => !davor.includes(x) || x.g === g && x.g !== e.g), g);
  return l.length ? `<br>${schonGegessen(l)} ${warEs(l)} ${s.art === "Nur Essen" ? "Dann geh zurück und lösch diesen Eintrag." : l[1] || l[0].du ? "Dann geh zurück und tipp oben auf „Korrektur“, dein Insulin bleibt drin." : `Dann lösch danach den Eintrag ${vonZeit(abs(l[0]))}.`}` : ""; };
const PEN = "Ja, mit Pen oder Spritze";      // eine Dosis vom Pen liegt nie in einer Pause, darum nennt nur sie dann die anderen Dosen darin
function rueckfrage(s) {
  const t = JETZT - s.vor;
  if (s.art === "Pumpe") return { titel: basalNeu(s) ? "Hast du das an deiner Pumpe schon umgestellt?" : "Hat deine Pumpe die Insulinabgabe gestoppt?", text: `<b>${basalNeu(s) ? `${s.pumpe} Basal: ${rateText(s)}, ${vonBis(t, wieDort(s, t, t + lies(s.dauer) * 60))} (${z(lies(s.dauer), 0)} h)` : `Pumpe pausiert ab ${zeitVon(t)}`}</b>${(a => a ? `<br>${neuerPod(abs(a), t) != null && a.art !== "Pausiert" ? "Noch notiert" : "Damit endet"}: ${name(a)}, seit ${zeitVon(abs(a))}.${nennt("zeit", a)}${neuerPod(abs(a), t) != null ? ` ${UmVon(neuerPod(abs(a), t))} hast du den Pod gewechselt${a.art === "Pausiert" ? ". Lief die Pumpe da schon wieder, " + (a === laufend() ? "geh zurück, tipp zuerst auf „Läuft wieder“ und trag das hier danach ein." : neuMit({ ...a, endeEingabe: null })) + " Sonst zählt die Pause zu lang." : `, damit war es schon zu Ende. ${beendbar(a) ? "Geh zurück, tipp zuerst auf „Vorzeitig beendet“ und trag das hier danach ein." : neuMit(a).replace(/^./, c => c.toUpperCase())}`}` : a.art === "Pausiert" && a !== laufend() ? " Lief die Pumpe schon früher wieder? Dann " + (neuGeht(a) ? "lösch danach die Pause im Verlauf und trag sie als „Weniger Basal“ um 100 % (0 IE/h) mit der richtigen Dauer neu ein. Sonst zählt sie zu lang." : ZU_ALT) : a.art === "Pausiert" ? " Lief die Pumpe schon früher wieder? Dann zurück, zuerst auf „Läuft wieder“ tippen und das hier danach eintragen. Sonst zählt die Pause zu lang." : " War das schon früher zu Ende? Dann " + (beendbar(a) ? "zurück, zuerst auf „Vorzeitig beendet“ tippen und das hier danach eintragen." : neuGeht(a) ? "lösch es danach im Verlauf und trag es mit der richtigen Dauer neu ein." : ZU_ALT)}` : "")(loestAb(t))}${keinBasal(s) && verzLaeuft(t) && !vorbeiUm(verzLaeuft(t), t) ? `<br>War die Pumpe pausiert, ist auch dein verzögerter Bolus ${vonZeit(abs(verzLaeuft(t)))} abgebrochen. Tipp dann in seinem Eintrag auf „Vorzeitig abgebrochen“.${nennt("nullverz", verzLaeuft(t))}` : ""}${!basalNeu(s) && verzLaeuft(t) ? `<br>${podVor(abs(verzLaeuft(t)), t) ? `${podVor(abs(verzLaeuft(t)), t)} dein verzögerter Bolus ${vonZeit(abs(verzLaeuft(t)))} schon abgebrochen.` : `Damit ist auch dein verzögerter Bolus ${vonZeit(abs(verzLaeuft(t)))} abgebrochen.`} Tipp danach in seinem Eintrag auf „Vorzeitig abgebrochen“.${nennt("abbruch", verzLaeuft(t))}` : ""}${!basalNeu(s) ? abbruchPasst(t) + inPauseDosen(t, Infinity, "lief die Pumpe da noch oder schon wieder. Prüf dann Beginn und Ende der Pause.") : keinBasal(s) ? abbruchPasst(t, undefined, true).replace("<br>", "<br>War die Pumpe pausiert: ") + inPauseDosen(t, Math.min(t + lies(s.dauer) * 60, neuerPod(t, t + lies(s.dauer) * 60) ?? Infinity), "stimmen Beginn oder Dauer nicht.").replace("<br>", "<br>War die Pumpe pausiert: ") : ""}${br(pumpeSatz(t, basalNeu(s) ? t + lies(s.dauer) * 60 : Infinity, "danach ", !basalNeu(s)))}${!basalNeu(s) || keinBasal(s) ? verstopftSatz(t) : ""}<br>Diese App steuert deine Pumpe nicht.`, ja: basalNeu(s) ? "Ja, umgestellt" : "Ja, gestoppt", nein: "Zurück", stil: "neutral", tu: "pumpe" };
  const nah = W.eintraege.filter(e => e.du && e.id !== s.aendern && Math.abs(t - abs(e)) <= 30).sort((a, b) => abs(a) - abs(b)), kurz = nah[0], d = lies(s.dosis);
  return { titel: `${kurz ? "Weitere " : ""}${z(d)} IE ${istVerz(s) ? "verzögert schon gestartet" : "schon abgegeben"}?`, text: `${kurz ? `<b>${nah.length > 1 ? `In dieser Zeit sind schon ${z(nah.reduce((a, e) => a + e.du, 0))} IE eingetragen (${nah.map(e => `${tagVon(abs(e)).replace(", ", " ")}${uhr(abs(e))}: ${z(e.du)} IE`).join(", ")}).` : `${UmVon(abs(kurz))} sind schon ${z(kurz.du)} IE eingetragen.`}</b><br>Neu: ` : ""}${kurz ? "" : "<b>"}${s.art}${mitKh(s) ? `, ${lies(s.kh)} g` : ""}, ${zeitVon(t)} Uhr${kurz ? "" : "</b>"}${mitKh(s) && essText(s) !== "normal" ? `<br>Essen wirkt ${essText(s)}` : ""}${istVerz(s) ? `<br>${verzText(d, lies(s.spaeter), lies(s.std))}` : ""}${abbruchHinweis(s)}${inPause(t)}${nullFrage(t)}${verstopftDanach(s)}${istVerz(s) || ohneVergleich(s) ? "" : (l => l.map(o => `<br>${o.frage}`).join("") + davorOffen(t).filter(o => !l.some(x => x.text === o.text)).map(o => `<br>Nur bei „${PEN}“: ${o.frage}`).join(""))(davorOffen(t, pauseUm(t)))}${!mitKh(s) && lies(s.kh) ? `<br><b>Die getippten ${lies(s.kh)} g werden nicht gespeichert.</b>` : ""}${mitKh(s) ? (l => l.length ? `<br>${schonGegessen(l)} ${warEs(l)} ${l.some(x => x.du) ? "Steht schon alles drin, trag es nicht nochmal ein. Kam nur Insulin dazu, geh zurück und tipp oben auf „Korrektur“." : "Dann geh zurück und tipp oben auf „Korrektur“."}` : "")(nenne(selbesEssen(s.art, lies(s.kh), t, s.essvor), lies(s.kh))) : ""}${s.pumpe ? "<br><b>Deine Pumpenänderung ist noch nicht notiert.</b>" : ""}<br>Diese App gibt kein Insulin ab.`, ja: "Ja, mit der Pumpe", ja2: istVerz(s) ? "" : PEN, nein: "Zurück", tu: "dosis" };
}
// Zucker jetzt unter der Sicherheitsgrenze, laut Sensor oder, wenn der nichts liefert, laut frischem Fingertest
const zuTief = () => { const v = ohneSensor() ? fingerFrisch(JETZT)?.wert : KURVE().at(-1)?.[1]; return v != null && v < jetztWert("Sicherheitsgrenze"); };
// Was einen verzögerten Bolus an der Pumpe abbricht: eine Pause oder der nächste verzögerte Bolus. Das Früheste zählt, egal in welcher Reihenfolge es eingetragen wird
const abbrecher = (t, std, id) => W.eintraege.filter(x => x.id !== id && (x.art === "Pausiert" ? abs(x) >= t : x.verz && abs(x) > t) && abs(x) < t + std * 60).sort((a, b) => abs(a) - abs(b))[0];
const plan = e => e.abbruch && e.geplant ? e.geplant : [e.du, e.spaeter, e.std];      // vor dem Abbruch
// Passt die Menge zur Zeit des Abbruchs? Zuerst der Sofortteil mit 1,5 IE je Minute, der Rest gleichmäßig. Nur ein Hinweis
const mengePasst = ([ganz, sp, st], von, bis, m) => { const sofort = ganz - sp, min = bis - von, etwa = sofort + sp * Math.min(1, min / 60 / st); return m > etwa + .5 || (m < etwa - .5 && min > sofort / 1.5 + 2) ? `Bis ${umVon(bis).replace(/^um /, "")} wären rund ${z(Math.round(etwa * 10) / 10)} IE abgegeben gewesen, sofort und verzögert zusammen. Stimmen Menge und Uhrzeit?` : ""; };
// Dosen, Pausen und Abbrüche: eine Regel für alle Stellen. Was offen ist, steht in der Rückfrage davor, im Eintrag, auf Heute, im Verlauf, bei der nächsten Dosis und neben Loops Zahl
// Die Uhrzeit geht in 5er-Schritten. Bis 4 Minuten ist es darum dasselbe Ereignis: Abbruch und Pause, Dosis und Ende der Pause. Nach dem Beginn einer Pause zählt jede Dosis, denn da ist offen, ob sie ankam
const FAST = 4;
const abbruchBis = std => (Math.round(std * 60) - FAST) / 60;
const nachPlan = (e, std) => e.abbruch && Math.round(std * 60) > Math.round(plan(e)[2] * 60) + FAST;      // ein Abbruch nach dem geplanten Ende geht nicht
const laufzeit = e => e.abbruch ? Math.min(e.std, plan(e)[2] + FAST / 60) : e.std;      // nach dem geplanten Ende kann ihn nichts mehr abgebrochen haben, auch wenn der Abbruch später drinsteht
const offenerAbbruch = e => e.verz ? einmal("abbruch", e, () => abbrecher(abs(e), e.abbruch ? abbruchBis(laufzeit(e)) : e.std, e.id)) : undefined;      // auch, wenn der Abbruch später drinsteht als das, was ihn auslöste
const inZeit = (e, von, bis) => e.du && !e.pen && abs(e) > von && abs(e) < bis - FAST;
const pausenfehler = e => einmal("pause", e, () => pumpen().find(p => p.art === "Pausiert" && inZeit(e, abs(p), ende(p))));
const pauseUm = t => pumpen().find(p => p.art === "Pausiert" && (ende(p) > JETZT ? abs(p) <= t : abs(p) < t && t < ende(p) - FAST));      // die Pause, in die eine Dosis um t fiele
// 100 % weniger kann eine nachgetragene Pause sein. Bei echten 0 IE/h kommt ein Bolus an, darum nur ein Hinweis und nichts Offenes
const ohneBasal = p => p.art === "Weniger" && (p.prozent === 100 || p.rate === 0);
const nullUm = t => pumpen().find(p => ohneBasal(p) && abs(p) < t && t < Math.min(ende(p), neuerPod(abs(p), ende(p)) ?? Infinity) - FAST);      // mit dem neuen Pod lief wieder das normale Basalinsulin
const nullBasal = e => e.du && !e.pen && !pausenfehler(e) && nullUm(abs(e));
// Was einen verzögerten Bolus beendet hat, genau eine Ursache. Rückfrage, Eintrag, vorgewählte Zeit und Blatt „Vorzeitig abgebrochen“ fragen alle hier, darum liest sie nie zwei verschiedene Zeiten
// Sicher sind Pause, nächster verzögerter Bolus und Podwechsel, davon zählt das Früheste. Nur ohne sie zählt, was ihn vielleicht beendet hat: 0 IE/h oder ein neuer Stand, auch davon das Früheste
const ursache = (von, std, id, ab) => {
  const bis = von + Math.round(std * 60), x = abbrecher(von, ab ? abbruchBis(std) : std, id), pod = neuerPod(von, x ? abs(x) : bis);
  if (pod != null) return { art: "neuerpod", um: pod, x };
  if (x) return { art: "abbruch", um: abs(x), x };
  const aus = pumpen().findLast(p => ohneBasal(p) && abs(p) >= von && abs(p) < von + (ab ? abbruchBis(std) : std) * 60), neu = umgestelltIn(von, bis, true);
  return aus && !(neu && neu[0] < abs(aus)) ? { art: "nullverz", um: abs(aus) } : neu ? { art: "umstellen", um: neu[0], was: neu[1] } : null;
};
const ursacheVon = e => einmal("ursache", e, () => ursache(abs(e), laufzeit(e), e.id, e.abbruch));
const vorbeiUm = (e, t) => sicher(ursacheVon(e)) && ursacheVon(e).um <= t;      // war um t sicher schon zu Ende
const sicher = u => !!u && ["abbruch", "neuerpod"].includes(u.art);
const bolusSatz = (u, knopf, wann = "") => !u ? "" : u.art === "neuerpod" ? `${UmVon(u.um)} hast du den Pod gewechselt. Damit ist dieser verzögerte Bolus abgebrochen. Tipp ${wann}im Eintrag auf „${knopf}“.` : u.art === "nullverz" ? `${UmVon(u.um)} steht deine Basalrate auf 0. War die Pumpe da pausiert, ist dieser verzögerte Bolus abgebrochen. Tipp dann im Eintrag auf „${knopf}“.` : `Seit ${zeitVon(u.um)} ${u.was}. Hast du dafür das Insulin unterbrochen oder den Pod gewechselt, ist dieser verzögerte Bolus seitdem abgebrochen. Tipp ${wann}im Eintrag auf „${knopf}“.`;
// Lag vor einer Pause oder dem nächsten Bolus um t schon ein Podwechsel, nennt der Satz den
const podVor = (von, t) => (p => p == null ? "" : `${UmVon(p)} hast du den Pod gewechselt, damit war`)(neuerPod(von, t));
// Was nur vielleicht zutrifft: steht im Eintrag, ist aber nicht offen. Dieselben Sätze stehen in der Rückfrage, egal welcher der beiden Einträge zuerst kam
const hinweisArten = e => [["null", nullBasal(e) ? `${UmVon(abs(e))} steht deine Basalrate auf 0. War die Pumpe da pausiert und kam das Insulin nie an, tipp im Eintrag auf ${nieAn([e])}.` : ""], ...(e.verz && !offenerAbbruch(e) && !nachPlan(e, e.std) ? [[ursacheVon(e)?.art, bolusSatz(ursacheVon(e), abKnopf(e))]] : []), ...(e.typ !== "Pumpe" || !beendbar(e) && !istLaufendePause(e) ? [] : [[pumpeUrsache(abs(e), ende(e))?.art, pumpeSatz(abs(e), ende(e), "", istLaufendePause(e))]]), ["pod", podVielleicht(e)]].filter(x => x[1]);      // ist der Abbruch selbst offen, geht das vor
const hinweise = e => hinweisArten(e).map(x => x[1]);
const offenes = e => {
  if (!e.du) return [];
  const x = offenerAbbruch(e), y = W.eintraege.find(y => offenerAbbruch(y) === e && ursacheVon(y).art === "abbruch"), l = [];
  if (x) l.push({ art: "abbruch", marke: e.abbruch ? "Abbruch berichtigen" : "Abbruch noch eintragen", text: `${podVor(abs(e), abs(x)) ? `${podVor(abs(e), abs(x))} dieser Bolus schon abgebrochen.` : `${UmVon(abs(x))} hat ${x.typ === "Pumpe" ? "die Pause" : "der nächste verzögerte Bolus"} diesen Bolus abgebrochen.`} Tipp im Eintrag auf „${abKnopf(e)}“.` });
  else if (nachPlan(e, e.std)) l.push({ art: "abbruch", marke: "Abbruch berichtigen", text: `Der Abbruch steht ${umVon(abbruchUm(e))}, geplant war das Ende schon ${umVon(abs(e) + plan(e)[2] * 60)}. Tipp im Eintrag auf „Abbruch berichtigen“.` });
  if (y) l.push({ art: "folge", text: `Dein verzögerter Bolus ${vonZeit(abs(y))} ist damit abgebrochen. Tipp in seinem Eintrag auf „${abKnopf(y)}“.` });
  if (pausenfehler(e)) l.push({ art: "pause", marke: neuGeht(e) ? "Dosis in der Pause klären" : "", text: pausenOffen(e), kurz: pausenOffen(e, true) });
  return l;
};
const marke = e => offenes(e).find(o => o.marke)?.marke;
// Was vor einer Dosis um t noch offen ist und in Loops Rechnung für sie steckt: 6 Stunden ab dem Ende des Bolus oder der Pause. Eine Pause, die schon genannt ist, nicht nochmal
const verzOffen = t => W.eintraege.filter(e => abs(e) <= t && (offenerAbbruch(e) || nachPlan(e, e.std)) && t - abs(e) - e.std * 60 < 360).sort((a, b) => abs(a) - abs(b) || a.du - b.du);
const davorOffen = (t, genannt) => {
  const l = [], d = W.eintraege.filter(e => abs(e) < t && (p => p && p !== genannt && t - Math.min(t, ende(p)) < 360)(pausenfehler(e))).sort((a, b) => abs(a) - abs(b));
  for (const y of verzOffen(t)) l.push((k => ({ kurz: `${k} ${y.abbruch ? "steht der Abbruch zu spät" : "fehlt der Abbruch"}.`, text: `${k} ${y.abbruch ? "steht der Abbruch zu spät" : "fehlt der Abbruch"}. Tipp in seinem Eintrag auf „${abKnopf(y)}“.`, frage: `${k} ${y.abbruch ? "steht der Abbruch zu spät. Berichtige ihn zuerst" : "fehlt noch der Abbruch. Trag ihn zuerst ein"}, sonst rechnet Loop falsch.` }))(`Beim verzögerten Bolus ${vonZeit(abs(y))}`));
  if (d.length) l.push((k => ({ kurz: k, text: `${k} Klär das in ${d.length > 1 ? "ihren Einträgen" : "ihrem Eintrag"}.`, frage: `${k} Klär das zuerst in ${d.length > 1 ? "ihren Einträgen" : "ihrem Eintrag"}, sonst rechnet Loop falsch.` }))(`Bei ${d.length > 1 ? "den Dosen" : "der Dosis"} ${undListe(d.map((e, i) => (i ? zeitVon : vonZeit)(abs(e))))} steht deine Pumpe als pausiert drin.`));
  return l.filter((o, i) => l.findIndex(x => x.text === o.text) === i);      // zwei in derselben Minute: ein Satz
};
const abKnopf = e => e.abbruch ? "Abbruch berichtigen" : "Vorzeitig abgebrochen";
// Neue Basalrate, andere Pumpenuhr und anderes Insulin beenden an der Pumpe, was gerade läuft
const faelltIn = (x, von, bis, gleich) => (gleich ? x >= von : x > von) && x < bis - FAST;      // gleich: Ein verzögerter Bolus zählt auch in derselben Minute, wie bei der Pause
const umstellHinweis = (t, pod) => {
  // Podwechsel (schon gespeichert): alle, bei denen er die Ursache ist. Neuer Stand: nur, wen nicht schon etwas Sicheres beendet hat
  const trifft = (von, bis) => pod ? neuerPod(von, bis) === t : faelltIn(t, von, bis) && neuerPod(von, bis) == null, art = pod ? "neuerpod" : "umstellen";
  const p = pumpen().find(e => beendbar(e) && trifft(abs(e), ende(e))), l = pumpen().find(e => istLaufendePause(e) && trifft(abs(e), Infinity)), v = W.eintraege.find(e => e.verz && (u => pod ? u?.art === "neuerpod" && u.um === t && (u.x || !nachPlan(e, e.std)) : faelltIn(t, abs(e), abbruchUm(e), true) && !sicher(u) && !nachPlan(e, e.std))(ursacheVon(e)));
  return `${p ? `<br>${pod ? "Damit ist auch" : "Hast du die Pumpe dafür umgestellt, ist damit auch"} beendet: ${name(p)}, seit ${zeitVon(abs(p))}. Tipp dort danach auf „Vorzeitig beendet“.${nennt(art, p)}` : ""}${v ? `<br>${pod ? "Damit" : "Hast du dafür das Insulin unterbrochen oder den Pod gewechselt,"} ist dein verzögerter Bolus ${vonZeit(abs(v))} abgebrochen. Tipp danach in seinem Eintrag auf „${abKnopf(v)}“.${nennt(art, v)}${nennt("abbruch", v)}` : ""}${l ? `<br>Deine Pumpe ist seit ${zeitVon(abs(l))} als pausiert notiert. Läuft sie jetzt wieder, tipp danach auf der Seite Heute auf „Läuft wieder“.${nennt(art, l)}` : ""}${zuSpaet(t, pod)}`; };
// Die Umstellung lief da noch, hat aber schon ein Ende, das dann zu spät ist. Ein Knopf dafür fehlt, darum neu eintragen. Bei einem neuen Stand nicht nach einer Pause fragen: Zum Umstellen gehört die Pause dazu
const neuMit = e => !neuGeht(e) ? ZU_ALT : e.art === "Pausiert" ? `lösch die Pause danach im Verlauf und trag sie ${e.endeEingabe == null ? "als „Weniger Basal“ um 100 % (0 IE/h) mit der richtigen Dauer neu ein." : "mit den richtigen Zeiten neu ein."}` : "lösch es danach im Verlauf und trag es mit der richtigen Dauer neu ein.";
const zuSpaet = (t, pod) => (e => e ? `<br>${name(e)} steht von ${vonBis(abs(e), ende(e))} drin. ${pod ? `War das mit dem neuen Pod schon ${umVon(t)} zu Ende, ` : `Hast du die Pumpe ${umVon(t)} dafür umgestellt, war es da schon zu Ende. Dann `}${neuMit(e)}` : "")(pumpen().find(e => !beendbar(e) && !istLaufendePause(e) && (pod ? neuerPod(abs(e), ende(e)) === t : e.art !== "Pausiert" && faelltIn(t, abs(e), ende(e)) && neuerPod(abs(e), ende(e)) == null)));
// Von der anderen Seite: Der neue Stand steht schon da, „Weniger“, „Mehr“ oder der verzögerte Bolus läuft in ihn hinein. Nur, wo sich wirklich etwas geändert hat
const standWechsel = (alt, jetzt, von, bis, gleich) => (alt || []).map(a => a.bis).filter(x => faelltIn(x, von, bis, gleich) && gleichWert(galt(alt, jetzt, x - 1)) !== gleichWert(galt(alt, jetzt, x)));
const umgestelltIn = (von, bis, gleich) => [["gilt eine neue Basalrate", W.werteAlt["Basalrate"], W.werte["Basalrate"]], ["ist ein anderes Insulin in der Pumpe", W.insulinAlt, W.insulin], ["zeigt deine Pumpe eine andere Uhrzeit", W.uhrAlt, W.pumpenuhr.abstand]].flatMap(([was, alt, jetzt]) => standWechsel(alt, jetzt, von, bis, gleich).map(x => [x, was])).sort((a, b) => a[0] - b[0])[0];
// Beim Wechsel bricht die Pumpe Weniger, Mehr und den verzögerten Bolus sofort ab (Handbuch Seite 42), der neue Pod gibt das normale Basalinsulin ab. In derselben Minute sagt die App nichts: Meist kam zuerst der neue Pod und dann der Bolus
const neuerPod = (von, bis) => W.umstaende.filter(u => u.art === "pod" && u.geloescht == null && faelltIn(u.beginn, von, bis)).map(u => u.beginn).sort((a, b) => a - b)[0];
const LAEUFT = wann => `Läuft die Pumpe seitdem wieder, tipp ${wann}auf der Seite Heute auf „Läuft wieder“.`;
// Weniger, Mehr und eine laufende Pause: auch hier genau eine Ursache, der erste Podwechsel, sonst der erste neue Stand
const pumpeUrsache = (von, bis) => (p => p != null ? { art: "neuerpod", um: p } : (u => u ? { art: "umstellen", um: u[0], was: u[1] } : null)(umgestelltIn(von, bis)))(neuerPod(von, bis));
const pumpeSatz = (von, bis, wann = "", pause) => (u => !u ? "" : u.art === "neuerpod" ? `${UmVon(u.um)} hast du den Pod gewechselt. ${pause ? LAEUFT(wann) : `Damit ist das hier beendet. Tipp ${wann}im Eintrag auf „Vorzeitig beendet“.`}` : `Seit ${zeitVon(u.um)} ${u.was}. ${pause ? LAEUFT(wann) : `Hast du die Pumpe dafür umgestellt, ist das hier seitdem beendet. Tipp ${wann}im Eintrag auf „Vorzeitig beendet“.`}`)(pumpeUrsache(von, bis));
const br = h => h && "<br>" + h;
const abbruchUm = e => abs(e) + Math.round(e.std * 60);
const stdNeu = v => z(Math.round((abbruchUm(eintrag(S.aendern)) - JETZT + v) / 60 * 100) / 100, 0);      // Beginn geändert oder Art gewechselt: Der Abbruch bleibt bei seiner Uhrzeit stehen
const abbruchPasst = (t, id, vielleicht) => { const e = W.eintraege.find(e => e.abbruch && e.id !== id && !(vielleicht && vorbeiUm(e, t)) && (id === undefined ? abs(e) <= t : abs(e) < t) && t < abs(e) + Math.round(laufzeit(e) * 60) - FAST); return e ? `<br>${podVor(abs(e), t) ? `${podVor(abs(e), t)} dein verzögerter Bolus ${vonZeit(abs(e))} schon abgebrochen.` : `Beim verzögerten Bolus ${vonZeit(abs(e))} steht der Abbruch erst ${umVon(abbruchUm(e))}.`} Tipp danach in seinem Eintrag auf „Abbruch berichtigen“.${nennt("abbruch", e)}${nennt("nullverz", e)}` : ""; };
const inPause = (t, was = "trag die Dosis danach ein") => (p => !p ? "" : ende(p) > JETZT ? `<br>Deine Pumpe ist seit ${zeitVon(abs(p))} als pausiert notiert. Läuft sie schon wieder, tipp zuerst auf „Läuft wieder“ und ${was}. Sonst rechnet Loop falsch.` : `<br>${UmVon(t)} steht deine Pumpe als pausiert drin (${vonBis(abs(p), ende(p))}). In der Pause gibt sie nichts ab. Kam die Dosis aus der Pumpe, stimmen die Zeiten der Pause nicht. Dann ${neuGeht(p) ? "lösch die Pause danach im Verlauf und trag sie mit den richtigen Zeiten neu ein." : ZU_ALT}`)(pauseUm(t));
// Pumpendosen in einer Pause: Entweder stimmen die Zeiten der Pause nicht, oder das Insulin kam nie an, oder es kam vom Pen
const ZU_ALT = "schreib Kevin eine Notiz. Neu eintragen geht nur bis 24 Stunden zurück.";
const nieAn = l => { const mit = l.some(e => e.g); return [mit ? "„Eintrag ändern“ und „Nur Essen“" : "", l.some(e => !e.g) ? `${mit ? "bei einer Korrektur auf " : ""}„Eintrag löschen“` : ""].filter(Boolean).join(", "); };
const nullFrage = t => pauseUm(t) || !nullUm(t) ? "" : `<br>${UmVon(t)} steht deine Basalrate auf 0. War die Pumpe da pausiert, gibt sie auch keinen Bolus ab. Kam die Dosis aus der Pumpe, stimmen dann Beginn oder Dauer nicht.`;
const inPauseDosen = (von, bis, kamAn, nur = () => true) => (l => l.length ? `<br>${UmVon(abs(l[0]))} hast du ${z(l[0].du)} IE${l.slice(1).map((e, i) => `${i === l.length - 2 ? " und" : ","} ${umVon(abs(e))} ${z(e.du)} IE`).join("")} mit der Pumpe eingetragen. Kam das Insulin an, ${kamAn} Kam es nie an, tipp danach im Eintrag auf ${nieAn(l)}.${l.every(neuGeht) ? " Kam es vom Pen, lösch den Eintrag danach und trag ihn neu ein." : ""}${nennt("pause", l)}${nennt("null", l)}` : "")(W.eintraege.filter(e => inZeit(e, von, bis) && nur(e)).sort((a, b) => abs(a) - abs(b)));
// Handbuch S. 209: Der Alarm „Verschluss“ kommt erst, wenn 3 bis 5 E fehlen. Nach 5 E sind das höchstens 35 Minuten, bei weniger muss Basalinsulin dazukommen, höchstens 5,5 Stunden. Eine Pumpendosis in dieser Zeit vor der Pause kam vielleicht nicht ganz an. Nur ein Satz in der Rückfrage, nichts Offenes
const verstopft = (t, neu) => { const pumpe = [...W.eintraege.filter(e => e.du && !e.pen && e.id !== neu?.id), ...(neu ? [neu] : [])], bis = t - 35; return pumpe.filter(e => abs(e) <= t && t - abs(e) <= 330 && !pausenfehler(e) && !stillVon(abs(e), t) && neuerPod(abs(e), t) == null && !standWechsel(W.insulinAlt, W.insulin, abs(e), t).length && pumpe.reduce((m, x) => m + (abs(x) >= abs(e) && abs(x) < bis ? x.du : 0), basalUm(abs(e)) * Math.max(0, bis - abs(e)) / 60) < 5).sort((a, b) => abs(a) - abs(b)); };
const verstopftSatz = t => (l => l.length ? `<br>War der Pod verstopft oder ausgefallen, ${l.length > 1 ? "kamen die Dosen" : "kam die Dosis"} ${undListe(l.map((e, i) => `${(i ? zeitVon : vonZeit)(abs(e))} (${z(e.du)} IE)`))} vielleicht nicht ganz an. Kam nichts an, tipp danach im Eintrag auf ${nieAn(l)}. Weißt du es nicht, schreib Kevin eine Notiz. Halt dich an deinen Plan vom Diabetesteam.${nennt("pod", l)}` : "")(verstopft(t));
// Die erste Pause oder 100 % weniger ab der Dosis. Kommt danach noch eine, war der Pod da schon geklärt. Kam dazwischen ein neuer Pod dran, auch wegen anderem Insulin, hat der pausierte die Dosis nie abgegeben
const stillVon = (von, bis = Infinity) => pumpen().filter(p => (p.art === "Pausiert" || ohneBasal(p)) && abs(p) >= von && abs(p) < bis).at(-1);
// Beim verzögerten Bolus steht schon da, was ihn wann beendet hat. Darum hier keine zweite Uhrzeit
const wannStill = (p, verz) => verz ? "Nach dieser Dosis" : UmVon(abs(p));
const podVielleicht = e => (p => p && verstopft(abs(p)).includes(e) ? `${wannStill(p, e.verz)} ${p.art === "Pausiert" ? "begann eine Pause" : "war deine Basalrate auf 0"}. War der Pod da verstopft oder ausgefallen, kam diese Dosis vielleicht nicht ganz an. Kam nichts an, tipp im Eintrag auf ${nieAn([e])}. Weißt du es nicht, schreib Kevin eine Notiz. Halt dich an deinen Plan vom Diabetesteam.` : "")(e.du && !e.pen && neuGeht(e) && stillVon(abs(e)));      // nach 24 Stunden hört es auf, wie die Marken
// Umgekehrt: Die Umstellung steht schon da, die Dosis davor kommt erst jetzt oder rutscht erst jetzt davor
const verstopftDanach = s => { const alt = eintrag(s.aendern), t = JETZT - s.vor; if (!mitDosis(s) || alt?.pen) return "";
  const neu = { id: s.aendern ?? -1, du: lies(s.dosis), zeit: t }, p = stillVon(t);
  return !p || alt && verstopft(abs(p)).includes(alt) || !verstopft(abs(p), neu).includes(neu) ? "" : `<br>${wannStill(p, istVerz(s))} ${p.art === "Pausiert" ? "beginnt eine Pause, die du notiert hast" : "steht deine Basalrate auf 0"}. War der Pod verstopft oder ausgefallen, kam diese Dosis vielleicht nicht ganz an. Kam aus der Pumpe nichts an, geh zurück und ${mitKh(s) ? "nimm „Nur Essen“" : alt ? "lösch den Eintrag" : "trag sie nicht ein"}. Weißt du es nicht, schreib Kevin eine Notiz. Halt dich an deinen Plan vom Diabetesteam.`; };
// Direkt nach dem Speichern neben Loops Zahl nur kurz, sonst rutscht der Text aus dem Bild. Im Eintrag steht alles
const pausenOffen = (e, kurz) => (p => kurz ? `${ende(p) > JETZT ? "Deine Pumpe ist als pausiert notiert. Läuft sie, tipp gleich auf „Läuft wieder“." : `${UmVon(abs(e))} steht deine Pumpe als pausiert drin. Was zu tun ist, steht im Eintrag.`}` : `${ende(p) > JETZT ? "Deine Pumpe ist noch als pausiert notiert. Kam das Insulin aus der Pumpe an, tipp auf der Seite Heute auf „Läuft wieder“." : `${UmVon(abs(e))} steht deine Pumpe als pausiert drin. Kam das Insulin aus der Pumpe an, ${neuGeht(p) ? "lösch die Pause im Verlauf und trag sie mit den richtigen Zeiten neu ein." : ZU_ALT}`} Kam es nie an, tipp im Eintrag auf ${nieAn([e])}.${neuGeht(e) ? " Kam die Dosis vom Pen? Dann stimmt die Pause: Lösch diesen Eintrag und trag ihn neu ein." : ""}`)(pausenfehler(e));
const DANN = "Tipp danach in seinem Eintrag auf „Vorzeitig abgebrochen“.";
const abbruchHinweis = s => {
  if (!istVerz(s)) return "";
  const ab = eintrag(s.aendern), t = JETZT - s.vor, bis = t + Math.round(lies(s.std) * 60), x = abbrecher(t, ab?.abbruch ? abbruchBis(lies(s.std)) : lies(s.std), s.aendern), alt = W.eintraege.find(e => e.verz && !e.abbruch && e.id !== s.aendern && abs(e) < t && abs(e) + e.std * 60 > t && !abbrecher(abs(e), (t - abs(e)) / 60, e.id));
  // Der Abbruch ist schon eingetragen: Passt er noch zum neuen Beginn?
  const berichtigen = !ab?.abbruch ? "" : nachPlan(ab, lies(s.std)) ? `Der Abbruch steht ${umVon(bis)}, geplant war das Ende dann schon ${umVon(t + plan(ab)[2] * 60)}. Stimmen die Zeiten?` : x && podVor(t, abs(x)) ? `${podVor(t, abs(x))} dieser hier schon abgebrochen.` : x ? `${UmVon(abs(x))} ${x.typ === "Pumpe" ? "ist die Pumpe als pausiert notiert" : "begann schon der nächste verzögerte Bolus"}. Damit war dieser hier schon da abgebrochen.` : lies(s.std) !== ab.std ? mengePasst(plan(ab), t, bis, ab.du) : "";
  return (x?.verz && !podVor(t, abs(x)) && !(ab && nachPlan(ab, lies(s.std))) ? nennt("folge", x) : "") + (berichtigen ? `<br>${berichtigen} ${x || nachPlan(ab, lies(s.std)) ? "Tipp" : "Wenn nicht, tipp"} danach auf „Abbruch berichtigen“.` : x && !ab?.abbruch ? `<br>${podVor(t, abs(x)) ? `${podVor(t, abs(x))} dieser verzögerte Bolus schon abgebrochen.` : x.typ === "Pumpe" ? `${UmVon(abs(x))} ist die Pumpe als pausiert notiert. Damit ist auch dieser verzögerte Bolus abgebrochen.` : `${UmVon(abs(x))} begann schon der nächste verzögerte Bolus. Damit ist dieser hier abgebrochen.`} ${DANN}` : "") + (x || ab && nachPlan(ab, lies(s.std)) ? "" : br(bolusSatz(ursache(t, lies(s.std), s.aendern, ab?.abbruch), abKnopf(ab || {}), "danach "))) + (alt ? `<br>${podVor(abs(alt), t) ? `${podVor(abs(alt), t)} dein verzögerter Bolus ${vonZeit(abs(alt))} schon abgebrochen.` : `Damit ist dein verzögerter Bolus ${vonZeit(abs(alt))} abgebrochen.`} ${DANN}${nennt("abbruch", alt)}` : "") + abbruchPasst(t, s.aendern ?? null);
};
// Die Rückfrage spielt das Speichern an einer Kopie durch, mit derselben Funktion (`TU.ja`) und einmal für jede Antwort. Dann vergleicht sie Satz für Satz, was in allen anderen Einträgen steht. Was sie noch nicht genannt hat, nennt sie am Ende
// Jeder Satz hat eine Art. Von wem die Rückfrage mit welcher Art schon spricht, steht mit der id unsichtbar dabei (`nennt`), denn dieselbe Uhrzeit kann bei mehreren Einträgen stehen
const nennt = (art, l) => [].concat(l).map(e => `<!--${e.id} ${art}-->`).join("");
const lesbar = e => [...(e.typ === "Pumpe" ? [["zeit", spanne(e)]] : []), ...offenes(e).map(o => [o.art, o.text]), ...(e.loop == null ? [] : davorOffen(abs(e), pausenfehler(e)).map(o => ["davor", o.text])), ...hinweisArten(e)];
const eintragsTexte = () => durchgang(() => new Map(W.eintraege.map(e => [e.id, { um: abs(e), was: e.typ === "Pumpe" ? name(e) : `${z(e.du || 0)} IE`, saetze: lesbar(e) }])));
const nachDemSpeichern = (tu, w) => vorschau("ja", w, { nochmal: true, frage: { tu } }, eintragsTexte).wert;
const andere = (davor, danach, text, selbst) => { const schon = new Set([...text.matchAll(/<!--(.+?)-->/g)].map(m => m[1])), gruppen = new Map();
  for (const [id, a] of [...davor].sort((a, b) => a[1].um - b[1].um)) {
    const b = danach.get(id); if (id === selbst || !b) continue;
    const dazu = b.saetze.filter(s => !a.saetze.some(x => x[1] === s[1])), weg = a.saetze.some(s => !b.saetze.some(x => x[1] === s[1])), neu = dazu.filter(s => !schon.has(`${id} ${s[0]}`)).map(s => s[1]).join(" ");
    if (!neu && (dazu.length || !weg || schon.has(id + " *"))) continue;
    const was = neu ? `sich dadurch: ${neu}` : b.saetze.some(s => s[0] !== "zeit") ? "ein Hinweis damit weg, ein anderer bleibt." : "der Hinweis damit weg."; gruppen.set(was, [...(gruppen.get(was) || []), { ...a, neu }]); }
  return [...gruppen].map(([was, l]) => { const viele = l.length > 1, neu = l[0].neu; return `<br>${neu ? viele ? "Auch die Einträge" : "Auch der Eintrag" : viele ? "Bei den Einträgen" : "Beim Eintrag"} ${undListe(l.map((a, i) => `${(i ? zeitVon : vonZeit)(a.um)} (${a.was})`))} ${neu ? viele ? "ändern" : "ändert" : "fällt"} ${was}`; }).join(""); };
const mitAnderen = f => { const davor = eintragsTexte(), selbst = f.tu === "aendern" ? S.aendern : ["laeuft", "loeschen"].includes(f.tu) ? S.id : null, je = [[undefined, f.ja], ...(f.ja2 ? [["pen", f.ja2]] : [])].map(([w, ja]) => [ja, andere(davor, nachDemSpeichern(f.tu, w), f.text, selbst)]);
  return { ...f, text: f.text + (je.every(x => x[1] === je[0][1]) ? je[0][1] : je.map(([ja, t]) => t.replaceAll("<br>", `<br>Nur bei „${ja}“: `)).join("")) }; };
// Loops Zahl ist da oder der Grund, warum es keine gibt
const fertigGerechnet = (e, zahl) => Object.assign(e, { grund: null, berechnet: JETZT }, zahl, { vergleich: zahl.loop == null ? "keiner" : "da" });
const passtNichtMehr = (s, e) => hatZahl(e) && ((!mitDosis(s) && !!e.du) || (!mitKh(s) && !!e.g) || (mitKh(s) && (lies(s.kh) !== e.g || s.tempo !== (e.tempo || "normal") || s.essvor !== (e.essvor || 0))) || Math.abs(JETZT - s.vor - (e.loopZeit ?? abs(e))) > 15 || istVerz(s));
function speichere(s, pen) {
  const alt = s.aendern && eintrag(s.aendern), t = JETZT - s.vor, v = istVerz(s);
  if (alt && eingaben(s) !== s.stand) MERKALT(alt);
  const e = alt || { id: ++nr, note: null, loop: null, pen: !!pen, eingabe: JETZT };
  if (alt && alt.grund === "verz" && !v) alt.grund = "geaendert";
  if (alt && passtNichtMehr(s, alt)) { if (alt.note) bewerte(alt, null); } if (alt && passtNichtMehr(s, alt)) Object.assign(e, { loopDamals: e.loop, loop: null, note: null, gekappt: false, vergleich: "keiner", grund: v ? "verz" : "geaendert" });
  if (alt) alt.loopZeit ??= abs(alt); if (alt && !v) { delete alt.abbruch; delete alt.geplant; }
  Object.assign(e, { zeit: t, typ: s.art, g: mitKh(s) ? lies(s.kh) : undefined, du: mitDosis(s) ? lies(s.dosis) : undefined, hypo: s.art === "Nur Essen" && s.hypo, tempo: mitKh(s) ? s.tempo : undefined, essvor: s.art === "Mahlzeit" ? s.essvor : undefined, verz: v, spaeter: v ? lies(s.spaeter) : undefined, std: v ? lies(s.std) : undefined });
  if (!alt && mitDosis(s)) {
    e.grund = v ? "verz" : s.vor > 15 ? "nachtrag" : ohneWert(JETZT) ? (W.sensor ? "alt" : "keinsensor") : IST("lernt") ? "lernt" : IST("unklar") || IST("uhr_falsch") ? "unklar" : null;
    e.vergleich = e.grund ? "keiner" : "rechnet"; if (rechnet(e) && ohneSensor()) e.finger = fingerFrisch(JETZT).id;
  }
  if (!alt) W.eintraege.unshift(e); if (!alt && rechnet(e) && !PROBE) RECHNE(e.id, s); return e;      // erst speichern, dann rechnen
}
const schluessel = () => [S.ansicht, S.blatt, S.schritt, S.wert, S.frage?.titel].join("|");
// Nach jedem Zeichnen: Wie hoch sind Kopf und Fuß wirklich, und wird es im Blatt zu eng? Bei großer Schrift und auf kleinen iPhones bliebe sonst neben den Ziffern kein Platz für das Feld. Gibt zurück, was rollt
const passeRand = () => {
  const kopf = T.querySelector(":scope > .test"), fuss = T.querySelector(":scope > .fuss");
  if (kopf) T.style.setProperty("--kopf", kopf.offsetTop + kopf.offsetHeight + "px");
  if (fuss) T.style.setProperty("--fuss", fuss.offsetHeight + "px");
};
const passeAn = () => {
  const b = T.querySelector(".blatt"), r = b?.querySelector(".rumpf");
  passeRand();
  b?.classList.remove("rollt");
  const zeile = parseFloat(getComputedStyle(T).fontSize), text = r?.querySelector("textarea");
  if (!r || r.scrollHeight <= r.clientHeight + 1 || r.clientHeight >= Math.max(90, 5 * zeile, text ? text.offsetHeight + 24 : 0)) return r;
  b.classList.add("rollt"); b.style.setProperty("--blattkopf", b.querySelector(".blattkopf").offsetHeight + "px");
  return b;
};
// In welches Textfeld tippt sie gerade? Jedes Mal neu fragen, nie merken
const tippt = () => { const feld = document.activeElement; return feld?.dataset?.eingabe && T.contains(feld) ? feld : null; };
// Wie weit Kopf und Meldung im rollenden Blatt oben verdecken
const obenVerdeckt = r => r.classList.contains("rollt") ? [...r.children].filter(e => e.matches(".blattkopf,.test,.meldezeile")).reduce((s, e) => s + e.offsetHeight, 0) : 0;
// Nach dem Malen und nach jeder Größenänderung: Was rollt, und ist das gewählte Feld zu sehen? hoehe: wo das Blatt vorher stand
// vonSelbst: Sie hat nicht getippt, vielleicht liest sie gerade weiter unten. Dann bleibt die Höhe, wie sie ist
const richteAus = (hoehe, vonSelbst) => {
  const r = passeAn(), ganz = r?.classList.contains("rollt");
  if (!r) return;
  if (hoehe != null) r.scrollTop = hoehe;
  if (hoehe != null && vonSelbst) return;
  // Rollt das ganze Blatt, verdecken Kopf und Ziffern oben und unten etwas
  const oben = obenVerdeckt(r), unten = ganz ? r.querySelector(".tasten")?.offsetHeight || 0 : 0;
  const mass = r.getBoundingClientRect().width / r.offsetWidth || 1, lageVon = e => (e.getBoundingClientRect().top - r.getBoundingClientRect().top) / mass + r.scrollTop - oben;
  const zeig = (e, nieUeber) => { const o = lageVon(e), hoch = r.clientHeight - oben - unten; if (o + e.offsetHeight > r.scrollTop + hoch) r.scrollTop = Math.min(o + e.offsetHeight - hoch + 6, nieUeber ? lageVon(nieUeber) - 6 : Infinity); return o; };
  const name = tippt() && r.querySelector("input[data-eingabe]"), an = name ? name.closest("label") : r.querySelector('.feld[aria-pressed=true]'), warnt = ganz && r.querySelector(".aktion .warn");
  if (warnt) zeig(warnt, an);
  // Ist das Feld bei sehr großer Schrift höher als der freie Platz, zählt die Zahl darin
  const zahlFeld = an && an.offsetHeight + 12 > r.clientHeight - oben - unten && an.querySelector("b") || an;
  if (zahlFeld) { const o = zeig(zahlFeld); if (o < r.scrollTop) r.scrollTop = Math.max(0, o - 6); }
  if (!ganz && S.blatt === "eintragen" && istVerz(S) && ["spaeter", "std"].includes(S.feld)) r.scrollTop = Math.min(r.scrollHeight, zahlFeld ? lageVon(zahlFeld) - 6 : Infinity);   // Davon später und Verteilt über zusammen zeigen, aber nie so weit, dass das gewählte Feld unter den Kopf rutscht
  const stoert = S.blatt === "eintragen" && /Überschneidet sich/.test(T.querySelector(".aktion")?.innerText || "") && r.querySelector("[data-tu=zeit]"); if (stoert) zeig(stoert, ganz && an);      // die Zeile Beginn muss zu sehen sein
  const neuZeile = S.blatt === "wert" && S.zeilen.length > (istBereich(S.wert) ? 2 : 1) && +S.feld >= S.zeilen.length - (istBereich(S.wert) ? 2 : 1) && r.querySelector("[data-tu=zeileneu]"); if (neuZeile) zeig(neuZeile, an);      // in der letzten Zeile auch „Uhrzeit hinzufügen“ zeigen
  const artZeile = S.blatt === "notiz" && S.zeigArt && r.querySelector(".liste > *"), artKnopf = r.querySelector(".arten [aria-pressed=true]"); S.zeigArt = false; if (artZeile && artKnopf) zeig(artZeile, artKnopf);      // nach der Auswahl zeigen, was dazugekommen ist
};
// Hat sich seit dem letzten Mal die Schrift oder die Größe des Bildschirms geändert?
let gemessen = "";
const neueGroesse = () => {
  const neu = [MASS.offsetWidth, T.offsetWidth, T.offsetHeight].join();
  if (neu === gemessen) return false;
  gemessen = neu;
  return true;
};
// Schriftgröße umgestellt oder Tastatur auf und zu. Nur nachmessen, nie malen: Verschwindet das Textfeld, geht am iPhone die Tastatur gleich wieder zu
const neuVermessen = () => {
  const feld = tippt();
  if (!feld) return richteAus(T.querySelector(".blatt.rollt, .rumpf")?.scrollTop);
  const r = passeAn();
  if (!r) return;
  const oben = obenVerdeckt(r);
  r.scrollTop += feld.getBoundingClientRect().top - r.getBoundingClientRect().top - oben - Math.max(4, (r.clientHeight - oben - feld.offsetHeight) / 2);
};
// Was gerade dasteht, je Teil der Text und seine Knoten. Ein Teil mit demselben Text wird nicht angefasst: Vorlesen, Rollen und ein Finger auf dem Knopf bleiben ungestört
const GEMALT = {};
// Jeder Tipp auf eine Ziffer ändert das Blatt. Tauschte er dabei auch die Tasten aus, ginge der nächste verloren: Am iPhone zählt ein Tipp nur, wenn beim Loslassen noch derselbe Knopf unter dem Finger liegt.
// Schnell getippt liegt der zweite Finger schon da, bevor der erste Tipp verarbeitet ist. Aus 4,5 IE würden 45 IE. Darum bleibt im selben Blatt jeder Knopf stehen, den es danach noch gibt, samt allem, worin er steckt. Alles andere wird neu gemalt
// Wer bleibt: Knöpfe mit demselben Namen und die Zeilen darum herum, in derselben Reihenfolge und so, dass möglichst viele Knöpfe stehen bleiben
const beschreibe = k => {
  if (k.nodeType !== Node.ELEMENT_NODE) return { k, namen: [] };
  const knoepfe = k.dataset.tu ? [k] : [...k.querySelectorAll("[data-tu]")];
  return { k, art: k.dataset.tu ? "Knopf" : `${k.nodeName} ${k.classList[0]}`, namen: knoepfe.map(b => `${b.dataset.tu} ${b.dataset.w}`) };
};
const werBleibt = (alte, neue) => {
  const a = alte.map(beschreibe).filter(x => x.namen.length), n = neue.map(beschreibe).filter(x => x.namen.length);
  const gleiche = a.map(x => n.map(y => x.art === y.art ? x.namen.filter(name => y.namen.includes(name)).length : 0));
  const beste = Array.from({ length: a.length + 1 }, () => Array(n.length + 1).fill(0)), stehen = new Map();
  for (let i = a.length - 1; i >= 0; i--)
    for (let j = n.length - 1; j >= 0; j--)
      beste[i][j] = Math.max(beste[i + 1][j], beste[i][j + 1], gleiche[i][j] && gleiche[i][j] + beste[i + 1][j + 1]);
  for (let i = 0, j = 0; i < a.length && j < n.length;) {
    if (gleiche[i][j] && beste[i][j] === gleiche[i][j] + beste[i + 1][j + 1]) stehen.set(n[j++].k, a[i++].k);
    else if (beste[i][j] === beste[i + 1][j]) i++;
    else j++;
  }
  return stehen;
};
const ersetze = (alte, neue, eltern) => {
  const danach = alte.at(-1)?.nextSibling ?? null, stehen = werBleibt(alte, neue), bleibt = new Set(stehen.values());
  alte.forEach(k => { if (!bleibt.has(k)) k.remove(); });
  // Von hinten nach vorn, dann ist immer klar, vor welchem Knoten der nächste steht
  let vor = danach;
  return [...neue].reverse().map(n => {
    const alt = stehen.get(n);
    if (alt) gleicheAn(alt, n); else eltern.insertBefore(n, vor);
    return vor = alt ?? n;
  }).reverse();
};
const gleicheAn = (alt, neu) => {
  for (const { name } of [...alt.attributes]) if (!neu.hasAttribute(name)) alt.removeAttribute(name);
  for (const { name, value } of neu.attributes) if (alt.getAttribute(name) !== value) alt.setAttribute(name, value);
  if (alt.innerHTML === neu.innerHTML) return;
  if (alt.dataset.tu) alt.replaceChildren(...neu.childNodes); else ersetze([...alt.childNodes], [...neu.childNodes], alt);
};
const male = (name, text, eltern, setze, imSelbenBlatt) => {
  const alt = GEMALT[name], sperre = !!SENDET?.lange, steht = alt?.knoten.length && alt.knoten.every(k => k.isConnected && k.parentNode === eltern);
  if (alt && alt.text === text && alt.sperre === sperre && alt.knoten.every(k => k.isConnected && k.parentNode === eltern)) return false;
  if (steht && text && imSelbenBlatt) {
    const neu = document.createElement("template");
    neu.innerHTML = text;
    GEMALT[name] = { text, sperre, knoten: ersetze(alt.knoten, [...neu.content.childNodes], eltern) };
    return true;
  }
  alt?.knoten.forEach(k => k.remove());
  const neu = document.createElement("template");
  neu.innerHTML = text;
  const knoten = [...neu.content.childNodes];
  if (knoten.length) setze(neu.content);
  GEMALT[name] = { text, sperre, knoten };
  return true;
};
// Sie hat getippt oder der Balken ist aufgegangen: Der Bildschirm zeigt es schon, nur der gemerkte Text muss nachziehen
// Wartet gerade ein neues Bild, steckt darin vielleicht noch etwas, das sie nicht sieht. Dann wird das Blatt nachher ganz gemalt
const schonGemalt = () => { if (GEMALT.blatt) GEMALT.blatt.text = faellig ? null : bildTeile(S).blatt || ""; };
function zeichne(vonSelbst) {
  faellig = 0;
  clearTimeout(wecker);
  const inhalt = T.querySelector(".inhalt"), hoehe = inhalt?.scrollTop || 0, blattHoehe = T.querySelector(".blatt.rollt, .rumpf")?.scrollTop || 0, altA = T.dataset.a, altB = T.dataset.b;
  const aktiv = T.contains(document.activeElement) ? document.activeElement : null, knopf = aktiv?.closest("[data-tu]"), merk = knopf && [knopf.dataset.tu, knopf.dataset.w], ein = aktiv?.dataset.eingabe, marke = ein && [aktiv.selectionStart, aktiv.selectionEnd];
  T.dataset.a = S.ansicht; T.dataset.b = [S.blatt, S.schritt, S.wert].join();
  // Von hinten nach vorn, dann ist immer klar, vor welchem Knoten ein neuer Teil steht
  const bild = bildTeile(S), imBlatt = !!bild.blatt?.includes(MELDEPLATZ), imSelbenBlatt = altB === T.dataset.b;
  // Eine Meldung schiebt das Blatt nach unten. Liegt schon der nächste Finger, kommt oder geht sie erst danach, sonst träfe er etwas anderes
  const meldungSpaeter = imBlatt && imSelbenBlatt && finger && performance.now() < fingerSeit + 1000 && (GEMALT.meldung?.text ?? "") !== (bild.meldung || "");
  if (meldungSpaeter) bild.meldung = GEMALT.meldung?.text ?? "";
  let danach = null, blattNeu = false;
  for (const name of [...TEILE].reverse()) {
    if (name === "meldung" && imBlatt) continue;
    const vor = danach, neu = male(name, bild[name] || "", T, inhalt => T.insertBefore(inhalt, vor), name === "blatt" && imSelbenBlatt);
    if (name === "blatt") blattNeu = neu;
    danach = GEMALT[name].knoten[0] || danach;
  }
  const blattTeil = T.querySelector(".blatt");
  if (imBlatt) {
    const platz = [...blattTeil.childNodes].find(k => k.nodeType === Node.COMMENT_NODE);
    if (male("meldung", bild.meldung, blattTeil, inhalt => platz.after(inhalt))) blattNeu = true;
  }
  const jetzt = T.querySelector(".inhalt");
  if (jetzt && jetzt !== inhalt && altA === S.ansicht) jetzt.scrollTop = hoehe;
  // Was hinter einem Blatt oder einer Rückfrage liegt, ist nicht zu bedienen und wird nicht vorgelesen
  T.querySelectorAll(":scope > .inhalt, :scope > .fuss").forEach(e => { e.inert = !!(S.blatt || S.frage); });
  if (blattTeil) blattTeil.inert = !!S.frage;
  if (SENDET?.lange) T.querySelectorAll("[data-tu]").forEach(e => { e.disabled = !(SENDET.ziffern && BEIM_TIPPEN.includes(e.dataset.tu)); });
  if (ein && S.frage) aktiv.blur();
  if (aktiv && !aktiv.isConnected) {
    if (merk) [...T.querySelectorAll(`[data-tu="${merk[0]}"]`)].find(e => e.dataset.w === merk[1])?.focus({ preventScroll: true });
    if (ein && !S.frage) { const e = T.querySelector(`[data-eingabe="${ein}"]`); if (e) { e.focus({ preventScroll: true }); e.setSelectionRange(...marke); } }
  }
  if (neueGroesse()) blattNeu = true;
  if (blattNeu) richteAus(altB === T.dataset.b ? blattHoehe : null, vonSelbst); else passeRand();
  hingerollt = T.querySelector(".blatt.rollt, .rumpf")?.scrollTop ?? null;
  GEZEICHNET();
  if (meldungSpaeter) zeichneBald();
}
// Zeichnen, das nicht von einem Tipp kommt: neue Minute, neuer Zucker, eine Meldung läuft ab. Es wartet
// - solange sie in ein Textfeld schreibt, bis zum nächsten Tipp oder 0,3 Sekunden nach dem Verlassen,
// - solange ein Finger auf dem Bildschirm liegt, höchstens 1 Sekunde. Wird ein Knopf zwischen Drücken und Loslassen ausgetauscht, kommt am iPhone kein Klick an
// Was bestimmt, wohin eine Ziffer geht und was sie heißt, zählt im selben Moment und in derselben Reihenfolge wie die Ziffern selbst. Sonst stünde nach „Deine Dosis“ und „4“ die 4 bei den Kohlenhydraten: 454 g
const BEIM_TIPPEN = ["taste", "feld", "art", "pumpe", "prozent", "verz", "zeileneu", "zeileweg"];
let hingerollt = null;
let faellig = 0, wecker = null, finger = false, fingerSeit = 0, ruheBis = 0;
const zeichneBald = () => {
  faellig ||= performance.now();
  clearTimeout(wecker);
  if (tippt()) return;
  const rest = (finger ? faellig + 1000 : ruheBis) - performance.now();
  if (rest > 0) wecker = setTimeout(zeichneBald, rest); else zeichne(true);
};
const kurzWarten = () => {
  ruheBis = performance.now() + 300;
  if (!faellig) return;
  clearTimeout(wecker);
  wecker = setTimeout(zeichneBald, 300);
};
for (const art of ["touchstart", "mousedown"]) document.addEventListener(art, () => { finger = true; fingerSeit = performance.now(); }, { passive: true, capture: true });
const fingerWeg = e => { if (!e.touches?.length) { finger = false; kurzWarten(); } };
for (const art of ["touchend", "touchcancel", "mouseup"]) document.addEventListener(art, fingerWeg, { passive: true, capture: true });
T.addEventListener("focusout", e => { if (e.target.dataset?.eingabe) kurzWarten(); });
function sagen(t) { S.meldung = t; const s = S; setTimeout(() => { if (S === s && S.meldung === t) { S.meldung = ""; zeichneBald(); } }, 3200); }
// „0“, „0,“, „0,0“ und „1,“ sind noch nicht fertig. Tippt sie das Feld noch einmal an oder war kurz woanders, geht die Zahl weiter. Sonst würden aus gewollten 0,5 IE 5 IE
const unfertig = v => /^(?:0|0,0|\d+,)$/.test(v);
function tippe(w) {
  const k = S.feld, imWert = S.blatt === "wert", ganz = imWert ? WDEF[S.wert].e === "mg/dL" : (k === "finger" || k === "kh" || k === "favg" || (k === "rate" && S.prozent)), lang = ganz || (imWert && WDEF[S.wert].e === "g");
  let v = (imWert ? S.zeilen[+k][1] : S[k]) || "";
  if (S.frisch && w !== "weg" && !unfertig(v)) v = "";
  if (w === "weg") v = v.slice(0, -1); else if (w === ",") { if (!ganz && !v.includes(",")) v = (v || "0") + ","; }
  else if (v.includes(",") ? v.split(",")[1].length < 2 : v.length < (lang ? 3 : 2)) v = v === "0" ? w : v + w;
  S.frisch = false; if (imWert) S.zeilen[+k][1] = v; else S[k] = v;
}
// Neuer Stand ab einer Zeit. Gleicher Wert mit späterem Beginn ist eine Berichtigung: Davor gilt wieder, was vorher galt
const neuerStand = (alt, jetzt, neu, bis) => {
  const g = gleichWert, l = [...alt.map(a => a.wert), jetzt].map((wert, i) => ({ wert, ab: i ? alt[i - 1].bis : TESTBEGINN, von: alt[i - 1] })), falsch = l.at(-1).ab, leg = (wert, ab, nur) => { alt.push({ wert: jetzt, bis: ab, eingabe: JETZT, nur }); jetzt = wert; };
  if (g(neu) === g(jetzt) && bis === falsch) return;
  if (g(neu) === g(jetzt) && bis > falsch) {
    const echt = l.filter(x => !x.von?.nur);      // ohne schon Zurückgenommenes und ohne die Stände, die nur beim Berichtigen entstanden
    while (echt.length && g(echt.at(-1).wert) === g(neu)) { const x = echt.pop(); if (x.von) x.von.nur = true; }      // so stand es, bevor sie diesen Wert eintrug
    if (echt.length) [...new Set([falsch, ...echt.map(x => x.ab).filter(ab => ab > falsch && ab < bis)])].sort((a, b) => a - b).forEach(ab => leg(echt.filter(x => x.ab <= ab && (x.ab !== falsch || x.ab === TESTBEGINN)).at(-1).wert, ab, true));      // ein Stand mit genau derselben falschen Zeit war nur vertippt
  }
  leg(neu, bis);
};
// Was beim Berichtigen für die Zeit davor wieder gilt, für die Rückfrage
const wiederDavor = (alt, jetzt, neu, bis) => { const p = alt.map(a => ({ ...a })); neuerStand(p, jetzt, neu, bis); return p.slice(alt.length, -1).map((x, i) => ({ ab: x.bis, wert: p[alt.length + i + 1].wert })); };
// Ändert sich zu dieser Zeit wirklich etwas? Sonst hat sie dafür an der Pumpe auch nichts umgestellt. Nur bei der Uhr sagt sie selbst „Umgestellt um“, da zählt das
const wechselt = (alt, jetzt, neu, t) => { const p = (alt || []).map(a => ({ ...a })); neuerStand(p, jetzt, neu, t); return gleichWert(galt(p, neu, t - 1)) !== gleichWert(galt(p, neu, t)); };
const gleichWert = v => JSON.stringify(v, (k, x) => typeof x === "string" && /^\d+(,\d*)?$/.test(x) ? lies(x) : x);      // „0,9“ und „0,90“ sind dasselbe
// Speichern ohne vorherige Rückfrage: Scheitert es, führt „Nochmal speichern“ dieselbe Aktion noch einmal aus. Zu vergleichen gibt es dann nichts, auch nicht mit einer Rückfrage von vorhin
const nichtGespeichert = tun => Object.assign(S, { nochmal: true, gefragt: undefined, frageVon: undefined, frage: { titel: "Nicht gespeichert", text: "Bitte nochmal speichern. Deine Pumpe ist nicht betroffen.", ja: "Nochmal speichern", nein: "Zurück", stil: "neutral", tu: "nochmal", tun } });
const scheitert = (...tun) => IST("fehler") && !S.nochmal && !!nichtGespeichert(tun);
// Fenster nach dem Speichern, zu entscheiden gibt es nichts. Der erste Satz beginnt nie mit „Auch“
const nurGesagt = (titel, mehr) => ({ titel, text: mehr.slice(4).replace(/^Auch d(?=er |ie )/, "D"), ja: "Verstanden", nein: "Schließen", stil: "neutral", tu: "nichts" });
const uhrMerken = (vor, seit, text) => {
  if (scheitert("zeitok")) return;
  const nurHinweis = S.zeitVon !== "pumpenuhr", neu = hier(JETZT) - vor, gleich = neu === W.pumpenuhr.abstand, h = gleich && (vor || seit === W.pumpenuhr.seit) ? "" : umstellHinweis(seit), davor = eintragsTexte();
  if (nurHinweis && gleich && vor) W.pumpenuhr.gleich = false; else {      // Antwort auf „Neue Uhrzeit am iPhone“, an der Pumpe hat sich nichts geändert: kein neuer Stand
    if (nurHinweis) W.uhrAlt.push({ wert: W.pumpenuhr.abstand, bis: seit, eingabe: JETZT }); else neuerStand(W.uhrAlt, W.pumpenuhr.abstand, neu, seit);
    W.pumpenuhr = { gleich: !vor, seit, abstand: neu };
  }
  ERLEDIGT("uhr_neu"); S = start({ ansicht: S.ansicht }); sagen(text);
  const mehr = h + andere(davor, eintragsTexte(), "<br>" + h) + (!nurHinweis || Math.abs(vor) < 15 ? "" : "<br>Stellst du die Pumpe später um, trag es gleich hier ein: Einstellungen, „Uhr an der Pumpe“. Sonst gelten deine Werte zur falschen Uhrzeit. " + UHR_STOPPT);
  if (mehr) S.frage = nurGesagt("Uhr an der Pumpe notiert", mehr);
};
const auf = (b, m) => { S.meldung = ""; S.blatt = b; Object.assign(S, m); };
// Die Suche nach dem Sensor ist zu Ende
const gesucht = (da, erst) => {
  if (S.blatt !== "verbinden") return;
  S.suche = false;
  if (da) heim(erst ? "Fertig eingerichtet." : "Dexcom G7 verbunden."); else S.nichtda = true;
};
const heim = t => { S = start({ ansicht: S.ansicht, ...S.danach }); if (t) sagen(t); };   // danach: Blatt, aus dem die Notiz geöffnet wurde
const hoch = () => { if (!S.zurueck) return heim(); S.blatt = S.zurueck; if (["werteblatt", "notiz"].includes(S.blatt)) S.zurueck = null; };
const favStand = s => JSON.stringify([s.favname.trim(), lies(s.favg), s.favt]);
const eingaben = s => JSON.stringify([s.art, lies(s.kh), lies(s.dosis), s.verz && lies(s.spaeter), s.verz && lies(s.std), s.verz, s.hypo, JETZT - s.vor, s.tempo, s.essvor]);
const abbruchStand = s => s.menge + "|" + (JETZT - (s.blatt === "zeit" ? s.vor : s.abVor));
const weitZurueck = e => Math.min(Math.max(JETZT - abs(e) + 360, 1440), Math.max(JETZT - TESTBEGINN, JETZT - abs(e)));      // beim Ändern: 24 Stunden, oder bis 6 Stunden vor die alte Uhrzeit, nie vor den Testbeginn
const spring = t => { S = start({ ansicht: S.ansicht, ...t }); };
// Was gerade offen ist, steht nach dem Verlassen, Sperren und Neustart wieder da. Ausnahme: Blätter, die gerade etwas abwarten
const unberuehrt = s => { if (s.blatt === "abbruch" || (s.blatt === "zeit" && s.ziel === "abbruch")) return s.standAb === abbruchStand(s); if (s.blatt === "zeit" && s.zurueck !== "einrichten" && ["ende", "uhr", "insulin", "andere"].includes(s.ziel)) return s.vor === s.vorStart; const b = s.blatt === "zeit" ? s.zeitVon : s.blatt === "arten" ? "notiz" : ["essen", "favliste"].includes(s.blatt) || (s.blatt === "fav" && favStand(s) === s.favAlt) ? "eintragen" : s.blatt; return !s.vor && (b === "eintragen" ? !s.aendern && !(s.kh || s.dosis || s.verz && (s.spaeter || s.std) || s.rate || s.pumpe) : b === "finger" ? !s.finger : b === "notiz" && !s.notizid && !s.notiztext.trim() && !s.notizart); };
// Die Uhr geht weiter, auch bei offenem Blatt. Dort steht „vor 30 Minuten“, gemeint ist aber die Uhrzeit, die sie gewählt hat. Darum wächst die Zahl mit, und die Uhrzeit bleibt stehen (T17)
// Nur ein unberührtes Blatt zeigt weiter „Jetzt“. Steht eine Rückfrage offen, gilt die Uhrzeit darin
// Das ist die einzige Liste dafür: Jedes Feld im Blatt, das „vor so vielen Minuten“ meint, gehört hierher. Die Brücke macht daraus beim Sichern Zeitpunkte
const ZEITFELDER = [["", ["vor", "vorStart", "vorAlt", "vorPumpe", "abVor", "seit"]], ["davor", ["vor"]], ["mahl", ["vor", "nur"]]];
const uhrDerPumpe = s => s.blatt === "zeit" && s.ziel === "andere";      // „Wie spät ist es an der Pumpe?“: Dort ist „vor“ der Unterschied der zwei Uhren und läuft mit
const jedeZeit = (s, f) => { for (const [teil, felder] of ZEITFELDER) { const o = teil ? s[teil] : s; for (const k of felder) if (typeof o?.[k] === "number" && !(!teil && uhrDerPumpe(s) && ["vor", "vorStart"].includes(k))) o[k] = f(o[k], teil ? teil + "." + k : k); } };
// „Eintragen“ hat zwei Hälften mit eigener Uhrzeit: die Dosis und die Umstellung an der Pumpe. Jede steht erst fest, wenn in ihr etwas getippt ist
const imEintragen = s => ["eintragen", "essen", "fav", "favliste"].includes(s.blatt === "zeit" ? s.zeitVon : s.blatt);
const pumpenTeil = s => imEintragen(s) && s.art === "Pumpe";
const pumpeGetippt = s => !!(s.pumpe || s.rate || s.dauer);
const dosisGetippt = s => !!(s.aendern || s.kh || s.dosis || s.verz && (s.spaeter || s.std));
// Steht die Uhrzeit fest, um die es im Blatt gerade geht? Eine offene Rückfrage nennt sie, also ja
const stehtFest = s => !!s.frage || (!imEintragen(s) ? !unberuehrt(s) : pumpenTeil(s) ? pumpeGetippt(s) : dosisGetippt(s));
// Dasselbe für jedes Zeitfeld. vorPumpe ist die Uhrzeit der anderen Hälfte, solange die Dosis offen ist, davor und mahl gehören immer zur Dosis
const festesFeld = s => (feld, v) => !!v || (!imEintragen(s) || ["vor", "vorAlt", "vorStart"].includes(feld) ? stehtFest(s) : feld === "vorPumpe" ? pumpeGetippt(s) : dosisGetippt(s));
const haltFest = (s, d) => {
  const fest = festesFeld(s);
  const grenze = m => m && m !== 360 && m !== 1440 ? m + d : m;      // „jetzt“, „6 Stunden“ und „24 Stunden zurück“ zählen immer ab jetzt, alles andere hängt an einem Zeitpunkt
  const anderesZiel = s.blatt === "zeit" && s.ziel && s.ziel !== "eintrag";
  if (!uhrDerPumpe(s)) { s.vmin = grenze(s.vmin); s.max = anderesZiel ? s.max + d : grenze(s.max); }
  const neu = [];
  jedeZeit(s, (v, feld) => { neu.push(fest(feld, v) ? v + d : v); return v; });      // zuerst alle entscheiden, dann ändern: „vor“ entscheidet mit
  jedeZeit(s, () => neu.shift());
  if (s.grenzen) s.grenzen = s.grenzen.map(grenze);
};
// Die Uhr der Pumpe springt nicht mit: Ändert sich der Abstand des iPhones, ändert sich ihr Unterschied zum iPhone genauso (Vertrag 6.1)
const pumpenUhrBleibt = (s, sprung) => {
  if (uhrDerPumpe(s)) { s.vor += sprung; s.vorStart += sprung; }
  if (typeof s.uhrVor === "number") s.uhrVor += sprung;
};
// Wie weit zurück eine Änderung reicht, hängt an der alten Uhrzeit. Bleibt das Blatt lange offen, rückt die Grenze mit, wie bei einem frisch geöffneten
const grenzeWaechstMit = s => {
  const e = s.aendern ? eintrag(s.aendern) : s.blatt === "zeit" && s.zeitVon === "notiz" && s.ziel === "eintrag" && W.notizen.find(n => n.id === s.notizid);
  if (!e) return;
  s.max = weitZurueck(e);
  if (s.aendern && s.grenzen) s.grenzen = [s.grenzen[0], s.max];
};
const uhrGeht = neu => {
  const d = neu - JETZT, offen = [S, W.offen].filter(Boolean), abstand = hier(JETZT);
  if (!d) return;
  offen.forEach(s => haltFest(s, d));
  JETZT = neu;
  offen.forEach(grenzeWaechstMit);
  offen.forEach(s => pumpenUhrBleibt(s, hier(JETZT) - abstand));
  offen.forEach(frageNeu);
};
// Andere Zeitzone oder neue Uhr am iPhone: Was sie schon getippt hat, behält Uhrzeit und Abstand von damals
const zoneNeu = zonen => {
  const abstand = hier(JETZT), offen = [S, W.offen].filter(s => s?.blatt);
  for (const s of offen) {
    const fest = festesFeld(s), zeiten = typeof s.notizende === "number" ? [s.notizende] : [];
    jedeZeit(s, (v, feld) => { if (fest(feld, v)) zeiten.push(JETZT - v); return v; });
    s.fest = { ...s.fest, ...Object.fromEntries(zeiten.map(t => [t, abstandUm(t, s)])) };
  }
  ZONEN = zonen;
  offen.forEach(s => pumpenUhrBleibt(s, hier(JETZT) - abstand));
};
// „Jetzt“ ist der Moment, in dem sie zum ersten Mal etwas getippt hat, mit Sekunden. Eine gewählte Uhrzeit ist die volle Minute (Vertrag 2.1)
const umFeld = s => pumpenTeil(s) ? "umPumpe" : "um";
const merkUm = () => {
  const feld = umFeld(S);
  if (S.blatt && stehtFest(S) && !nurStehengeblieben(S)) S[feld] ??= GENAU();
  else if (S.blatt) laeuftWieder(S, feld);
  raeume(S);
};
// Alles wieder gelöscht: „Jetzt“ läuft wieder mit, und die nächste Ziffer legt neue Sekunden fest (Vertrag 6.1). Eine gewählte Uhrzeit bleibt
const nurStehengeblieben = s => s.blatt !== "zeit" && !!s.vor && s[umFeld(s)] != null && Math.floor(s[umFeld(s)]) === JETZT - s.vor && !stehtFest({ ...s, vor: 0 });
const laeuftWieder = (s, feld) => {
  if (nurStehengeblieben(s)) {
    const d = s.vor;
    s.vor = 0;
    if (s.mahl) Object.assign(s.mahl, { vor: Math.max(0, s.mahl.vor - d), nur: Math.max(0, s.mahl.nur - d) });
  }
  s[feld] = null;
};
// In S.fest zählt nur, was im Blatt gerade vorkommt (Vertrag 4.3)
const raeume = s => {
  if (!s.fest) return;
  const fest = festesFeld(s), da = [s.notizende, s.zeitAb, s.standAb && +s.standAb.split("|")[1], pumpenTeil(s) && JETZT - s.vor + lies(s.dauer) * 60];
  jedeZeit(s, (v, feld) => { if (fest(feld, v) && (s.blatt === "zeit" || !["vorStart", "vorAlt"].includes(feld))) da.push(JETZT - v); return v; });
  s.fest = Object.fromEntries(Object.entries(s.fest).filter(([t]) => da.includes(+t)));
};
const genau = (t, s = S) => Math.floor(s[umFeld(s)] ?? NaN) === t ? s[umFeld(s)] : t;
// Probelauf: führt eine Aktion an einer Kopie aus und zeigt, was danach dastünde. An W und S ändert sich nichts, gerechnet wird auch nichts
// `bucht`: Die Aktion würde etwas speichern. Was nur das Aussehen ändert oder iOS aufruft, darf nicht zur Probe laufen (OHNE_PROBE)
let PROBE = false;
const OHNE_PROBE = ["aussen", "modus", "design", "bildwahl", "bildweg", "suchen", "vorbereiten"];
const buch = () => JSON.stringify({ ...W, offen: null });
const vorschau = (tu, w, mehr, lies) => {
  const W0 = W, S0 = S, nr0 = nr, taub = sperrBis, probe0 = PROBE, davor = buch();
  try { W = structuredClone(W); S = { ...structuredClone(S), ...mehr }; PROBE = true; TU[tu](w); return { W, S, nr, bucht: buch() !== davor, wert: lies?.() }; }
  finally { W = W0; S = S0; nr = nr0; sperrBis = taub; PROBE = probe0; }
};
// Verglichen wird nur, was sie lesen kann. Die Merker dazwischen nennen Einträge mit ihrer Zahl, und die ist nach einem Neustart eine andere
const ohneMerker = text => (text ?? "").replace(/<!--.*?-->/g, "");
const gleicheFrage = (a, b) => a.titel === b.titel && ohneMerker(a.text) === ohneMerker(b.text);
// Die Rückfrage, wie sie jetzt lauten würde. null: Es gibt nichts mehr zu fragen, zum Beispiel weil der Eintrag weg ist
const nochmalGefragt = s => {
  const S0 = S; S = s;
  try { return vorschau(...s.frageVon, { frage: null, nochmal: false, meldung: "" }).S.frage; } catch { return null; } finally { S = S0; }
};
// Eine offene Rückfrage wird neu gerechnet, sobald sich etwas ändern konnte: die Uhr, der Tag, ein Eintrag. Steht dann etwas anderes da, sagt sie das, und die Knöpfe sind kurz taub (Vertrag 4.3)
// „Nicht gespeichert“ und Fenster mit „Verstanden“ bleiben, wie sie sind, und solange sie auf den Kern wartet auch alles andere
const frageNeu = s => {
  if (SENDET || !s.frage || !s.frageVon || s.nochmal) return;      // Fenster mit „Verstanden“ haben nie ein frageVon
  const neu = nochmalGefragt(s);
  if (!neu) { s.frage = null; if (s === S) sagen(SATZ.geaendert); return; }
  if (gleicheFrage(neu, s.frage)) return;
  s.frage = { ...neu, neu: true }; if (s === S) sperrBis = performance.now() + 400;
};
// „Nochmal speichern“, vielleicht erst am nächsten Morgen: Stimmt die Rückfrage dahinter nicht mehr Wort für Wort, steht die neue da, und gebucht ist nichts
const nochmalAnders = () => {
  if (!S.nochmal || !S.frageVon || !S.gefragt) return false;
  const neu = nochmalGefragt(S);
  if (neu && gleicheFrage(neu, S.gefragt)) return false;
  Object.assign(S, { nochmal: false, pen: undefined, frage: neu && { ...neu, neu: true } });
  if (!neu) sagen(SATZ.geaendert);
  return true;
};
// Zwischen „Ja“ und der Antwort des Kerns: Alles ist gesperrt, nach einer Sekunde steht S2 da. null heißt, sie wartet auf nichts
let SENDET = null;
// Das hat der Kern schon: den gebuchten Eintrag zeigen. „Eintrag ändern“ gibt es nur bei Dosis und Essen, sonst steht nur der erste Satz da (Entscheidung 12). Ohne id: Notiz, Wert, Insulin, Pumpenuhr
const schonDa = id => {
  const e = eintrag(id);
  S = start(e ? { ansicht: S.ansicht, blatt: "eintrag", id } : { ansicht: S.ansicht });
  sagen(e && hatAendern(e) ? SATZ.schonDa : SATZ.schonDa.split(". ")[0] + ".");
};
// Den Eintrag gibt es nicht mehr oder er sieht anders aus als beim Öffnen: Blatt zu, der neue Stand steht da (Entscheidung 11)
const nichtMehrSo = () => { S = start({ ansicht: S.ansicht }); sagen(SATZ.geaendert); };
const abgelehnt = neueDosis => { const [titel, ...rest] = SATZ.abgelehnt.split(". "); S.frage = { titel, text: rest.join(". ") + (neueDosis ? " <b>Nicht nochmal Insulin abgeben.</b>" : ""), nein: "Zurück", tu: "nichts" }; };
// Loops Zahl geht erst nach einem Moment auf, damit sie zuerst sieht, dass ihre Dosis gespeichert ist
const deckeAuf = () => { sperrBis = performance.now() + 400; const s = S; setTimeout(() => { if (S === s) { s.offen = true; T.querySelector(".vergleich")?.classList.add("offen"); schonGemalt(); } }, 400); };
// Nach einem „Ja“ ließ es sich nicht speichern: dieselbe Rückfrage noch einmal, mit derselben Antwort (Pumpe oder Pen)
const frageGescheitert = (f, w) => {
  S.nochmal = true;
  if (f === "dosis") S.pen = w;
  S.frage = { titel: "Nicht gespeichert", text: `Bitte nochmal speichern${f === "dosis" ? ", <b>nicht nochmal Insulin abgeben</b>" : ""}. Deine Pumpe ist nicht betroffen.`, ja: "Nochmal speichern", nein: "Zurück", stil: "neutral", tu: f };
};
const TU = {
  aussen: () => { A.aussen = !A.aussen; ANZIEHEN(); },
  tab: w => S.ansicht = w, aussehen: () => auf("aussehen"), modus: w => { A.modus = w; ANZIEHEN(); }, design: w => { A.design = w; ANZIEHEN(); }, bildwahl: () => BILDWAHL(), bildweg: () => { A.bild = null; ANZIEHEN(); },
  werteblatt: () => auf("werteblatt", { zurueck: null }), tipps: () => auf("tipps", { zurueck: null }), iphone: () => IPHONE(), verbinden: () => auf("verbinden", { suche: !!W.suche, nichtda: false }), eintragen: () => S = start({ blatt: "eintragen" }),
  suchen: () => { S.suche = W.suche = true; S.nichtda = false; SUCHEN(); },
  abbrechen: () => {
    const neu = S.blatt === "eintragen" && !S.aendern && (S.kh || S.dosis || S.verz && (S.spaeter || S.std) || S.rate || S.pumpe), geaendert = S.blatt === "eintragen" && S.aendern && eingaben(S) !== S.stand;
    if (neu) S.frage = { titel: "Eingabe verwerfen?", text: "Es wird nichts gespeichert.", ja: "Verwerfen", nein: "Weiter eintragen", stil: "rot", tu: "weg" };
    else if (S.blatt === "finger" && S.finger) S.frage = { titel: "Eingabe verwerfen?", text: "Der Zuckerwert wird nicht gespeichert.", ja: "Verwerfen", nein: "Weiter eintragen", stil: "rot", tu: "weg" };
    else if (S.blatt === "notiz" && notizAnders(S)) S.frage = { titel: "Notiz verwerfen?", text: S.notiztext.trim() !== S.notizalt ? "Dein Text ist dann weg." : S.notizid ? "Die alte Notiz bleibt, wie sie war." : "Es wird nichts gespeichert.", ja: "Verwerfen", nein: "Weiter schreiben", stil: "rot", tu: "weg" };
    else if (geaendert) S.frage = { titel: "Änderung verwerfen?", text: "Der alte Eintrag bleibt, wie er war.", ja: "Verwerfen", nein: "Weiter ändern", stil: "rot", tu: "weg" };
    else heim();
  },
  art: w => { if (w === "Mahlzeit" && S.hypo) { S.hypoWar = S.tempoAuto ? "schnell" : "eigen"; TU.hypo(); } else if (w === "Nur Essen" && S.hypoWar) { if (S.hypoWar === "eigen") S.hypo = true; else if (!S.hypo) TU.hypo(); S.hypoWar = false; } if (w === "Pumpe" && S.art !== "Pumpe") { S.davor = { art: S.art, vor: S.vor }; S.vor = S.vorPumpe || 0; } else if (w !== "Pumpe" && S.art === "Pumpe") { S.vorPumpe = S.vor; if (S.davor) S.vor = S.davor.vor; } if (w !== S.art && w !== "Pumpe") { if (w === "Nur Essen" && (S.aendern || S.essvor)) { const nur = Math.max(0, S.vor - S.essvor); wieDort(S, JETZT - S.vor, JETZT - nur); S.mahl = { vor: S.vor, essvor: S.essvor, nur }; Object.assign(S, { vor: nur, essvor: 0 }); } else if (w !== "Nur Essen" && S.mahl) { const essen = JETZT - S.vor; Object.assign(S, { vor: Math.min(S.aendern ? S.max : 1440, Math.max(0, S.mahl.vor + S.vor - S.mahl.nur)), essvor: S.mahl.essvor }); wieDort(S, essen, JETZT - S.vor); S.mahl = null; } if (w !== "Nur Essen" && eintrag(S.aendern)?.abbruch) S.std = stdNeu(S.vor); } S.art = w; S.frisch = true; S.feld = w === "Pumpe" ? "rate" : w === "Korrektur" ? "dosis" : "kh"; }, feld: w => { S.feld = w; S.frisch = true; }, taste: tippe,
  verz: () => { S.verz = !S.verz; S.frisch = true; S.feld = S.verz ? "spaeter" : "dosis"; }, prozent: () => { S.prozent = !S.prozent; S.rate = ""; S.feld = "rate"; S.frisch = true; }, hypo: () => { S.hypo = !S.hypo; if (S.hypo && S.tempo === "normal") { S.tempo = "schnell"; S.tempoAuto = true; } else if (!S.hypo && S.tempoAuto) { S.tempo = "normal"; S.tempoAuto = false; } },
  notiz: () => { const e = ["vergleich", "eintrag"].includes(S.blatt) && eintrag(S.id), seite = e ? `${S.blatt === "vergleich" ? "Vergleich" : "Eintrag"} vom ${datumKurz(tagNr(abs(e)))}, ${uhr(abs(e))}` : SEITEN[S.ansicht]; S = start({ ansicht: S.ansicht, blatt: "notiz", seite, danach: e ? { blatt: S.blatt, id: S.id, offen: true } : null }); }, notizoeffne: w => { const n = W.notizen.find(n => n.id === +w); auf("notiz", { notizid: n.id, notiztext: n.text, notizalt: n.text, notizart: umstandVon(n)?.art ?? null, notizende: umstandVon(n)?.ende ?? null, vor: JETZT - abs(n) }); },
  notizart: w => { S.notizart = S.notizart === w ? null : w; S.zeigArt = true; if (S.notizende <= JETZT - S.vor) S.notizende = null; }, notizendeweg: () => S.notizende = null, arten: () => auf("arten", { zurueck: "notiz" }), artzeigen: w => W.artenWeg = W.artenWeg.includes(w) ? W.artenWeg.filter(x => x !== w) : [...W.artenWeg, w],
  notizok: () => {
    if (scheitert("notizok")) return;
    const text = S.notiztext.trim(), n = W.notizen.find(n => n.id === S.notizid), art = S.notizart, ende = notizEnde(S), t = n && !art ? abs(n) : JETZT - S.vor, q = Z();
    if (n && !notizAnders(S)) return heim("Notiz gespeichert.");
    // Nur ein erstes Ende ergänzt die Zeile. Jede andere Änderung setzt bei der alten `geloescht` und legt eine neue an, sonst wäre das Alte still weg
    let u = umstandVon(n); const davor = (art === "pod" || u?.art === "pod") && eintragsTexte(), wechsel = art === "pod" && !(u?.art === "pod" && u.beginn === t); if (u && u.art === art && u.beginn === t && (u.ende == null || u.ende === ende)) u.ende = ende; else { if (u) u.geloescht = JETZT; u = art ? { id: ++nr, art, beginn: t, ende, eingabe: JETZT, geloescht: null } : null; if (u) W.umstaende.push(u); }
    const zucker = n && t === abs(n) ? n.zucker : t < JETZT ? (v => !v || !W.sensor ? "kein Wert" : `${v <= 40 ? "TIEF" : v >= 400 ? "HOCH" : v} um diese Zeit`)(KURVE().filter(([m]) => m <= t && m >= t - 15).at(-1)?.[1]) : zahl(q) ? [q.g, q.wort].filter(Boolean).join(", ") : q.weg ? "kein Wert" : q.g;
    const neu = { text, zeit: t, zucker, umstand: u?.id ?? null, neu: true };      // die Notiz trägt dieselbe Zeit wie der Beginn, daran findet Kevin beides zusammen
    if (n) Object.assign(n, { ...neu, gesendet: n.gesendet || !n.neu }); else W.notizen.push({ id: ++nr, seite: S.seite, ...neu });
    heim(n ? "Notiz gespeichert." : "Notiz gespeichert. Du findest sie unter Daten.");
    // Neu, geändert oder keiner mehr: Was sich dadurch in den Einträgen ändert, steht in einem Fenster danach. Die App ändert von selbst nichts
    const h = wechsel ? umstellHinweis(t, true) : "", mehr = davor && h + andere(davor, eintragsTexte(), h); if (!mehr) return;
    S.frage = nurGesagt(art === "pod" ? "Pod gewechselt notiert" : "Notiz geändert", mehr);
  },
  notizweg: () => { S.frage = { titel: "Notiz löschen?", text: (n => [!n.neu ? "Kevin hat sie schon bekommen." : n.gesendet ? "Kevin hat die frühere Fassung schon bekommen, diese hier nicht." : umstandVon(n) ? n.text ? "Kevin bekommt deinen Text dann nicht." : "" : "Kevin bekommt sie dann nicht.", umstandVon(n) ? "Art und Uhrzeit bleiben in der Datei, als gelöscht markiert." : ""].filter(Boolean).join(" "))(W.notizen.find(n => n.id === S.notizid)), ja: "Löschen", nein: "Behalten", stil: "rot", tu: "notizweg" }; S.frage = mitAnderen(S.frage); },
  essen: () => auf("essen", { essAlt: [S.tempo, S.essvor, S.tempoAuto], feldAlt: S.feld }), essenzurueck: () => { [S.tempo, S.essvor, S.tempoAuto] = S.essAlt || ["normal", 0]; S.blatt = "eintragen"; }, essenok: () => S.blatt = "eintragen", inessen: () => { S.blatt = "essen"; S.feld = S.feldAlt || "kh"; S.frisch = true; },
  zuessen: () => { if (S.blatt === "fav" && favStand(S) !== S.favAlt) S.frage = { titel: "Eingabe verwerfen?", text: "Das Lieblingsessen wird nicht gespeichert.", ja: "Verwerfen", nein: "Weiter eintragen", stil: "rot", tu: "favzurueck" }; else TU.inessen(); },
  tempo: w => { S.tempo = w; S.tempoAuto = false; }, essvor: w => S.essvor = Math.min(60, Math.max(-60, S.essvor + +w)),
  favnehmen: w => { const f = W.fav.find(f => f.id === +w); Object.assign(S, { kh: String(f.g), tempo: f.t, tempoAuto: false, blatt: "eintragen", feld: S.art === "Mahlzeit" ? "dosis" : "kh", frisch: true }); },
  favneu: () => auf("fav", { favid: null, favname: "", favg: S.kh || "", favt: S.tempo, feld: "favg", frisch: true, favAlt: favStand({ favname: "", favg: S.kh || "", favt: S.tempo }) }), favliste: () => auf("favliste"), favoeffne: w => { const f = W.fav.find(f => f.id === +w); auf("fav", { favid: f.id, favname: f.n, favg: String(f.g), favt: f.t, feld: "favg", frisch: true }); S.favAlt = favStand(S); }, favtempo: w => S.favt = w,
  favok: () => { const f = { id: S.favid || ++nr, n: S.favname.trim(), g: lies(S.favg), t: S.favt }; if (S.favid) W.fav = W.fav.map(x => x.id === f.id ? f : x); else W.fav.push(f); TU.inessen(); },
  favweg: () => { const f = W.fav.find(f => f.id === S.favid); S.frage = { titel: `„${esc(f.n)}“ löschen?`, text: "Deine Einträge bleiben, nur die Vorlage ist weg.", ja: "Löschen", nein: "Behalten", stil: "rot", tu: "favweg" }; },
  fingertest: () => S = start({ blatt: "finger", feld: "finger" }), fingerok: () => { if (scheitert("fingerok")) return; const t = JETZT - S.vor; W.eintraege.unshift({ id: ++nr, eingabe: JETZT, typ: "Zucker", wert: lies(S.finger), zeit: t }); heim(`Gespeichert: ${lies(S.finger)} mg/dL.`); },
  wirkt: () => auf("wirkt"), testende: () => auf("testende"), meldungen: () => auf("meldungen", { zurueck: null }), hinweisweg: () => { const h = HINWEIS(); ERLEDIGT(h); if (h !== "aenderung_fehlt") sagen("Hinweis ausgeblendet."); },
  pumpenuhrblatt: () => auf("pumpenuhr", { zurueck: S.blatt === "einrichten" ? "einrichten" : null }),
  pumpenuhr: w => {
    // „Ja, dieselbe“ auf „Neue Uhrzeit am iPhone“, und die Pumpe zeigt wirklich schon dasselbe: Da gibt es nichts zu fragen (Vertrag 3.6)
    if (w === "ja" && S.blatt !== "pumpenuhr" && IST("uhr_neu") && W.pumpenuhr.abstand === hier(JETZT)) {
      if (scheitert("pumpenuhr", w)) return;
      W.pumpenuhr.gleich = true;
      ERLEDIGT("uhr_neu");
      S = start({ ansicht: S.ansicht });
      sagen("Notiert.");
      return;
    }
    if (S.zurueck === "einrichten" && w === "ja") { W.pumpenuhr = { gleich: true, seit: null, abstand: hier(JETZT) }; hoch(); } else if (w === "ja") Object.assign(S, { ziel: "uhr", zeitVon: S.blatt, vorAlt: 0, grenzen: [0, 360], vor: S.blatt === "pumpenuhr" && !IST("uhr_neu") && pumpeGleich() && W.uhrAlt.length ? JETZT - W.uhrAlt.at(-1).bis : 0, vmin: 0, max: JETZT - TESTBEGINN, blatt: "zeit" }); else Object.assign(S, { ziel: "andere", zeitVon: S.blatt, vorAlt: 0, grenzen: [0, 360], vor: uhrzeitDiff(hier(JETZT), W.pumpenuhr.abstand), vmin: -720, max: 720, blatt: "zeit" }); S.vorStart = S.vor; },
  bestaetigt: () => S.frage = { titel: "Hat Kevin geschrieben, dass die Datei lesbar ist?", text: "Nur dann ist sicher, dass nichts verloren geht.", ja: "Ja, hat er", nein: "Noch nicht", stil: "neutral", tu: "bestaetigt" },
  pumpe: w => { if (!S.pumpe) S.prozent = true; if (S.pumpe !== w) S.rate = ""; S.pumpe = w; S.feld = "rate"; S.frisch = true; }, blattzurueck: () => { if ((S.blatt === "wert" && (JSON.stringify(S.zeilen) !== S.standWert || S.seit != null)) || (S.blatt === "abbruch" && abbruchStand(S) !== S.standAb)) S.frage = { titel: "Eingabe verwerfen?", text: "Es wird nichts gespeichert.", ja: "Verwerfen", nein: "Weiter eintragen", stil: "rot", tu: "zurueck" }; else hoch(); },
  zeit: w => { Object.assign(S, { ziel: w, zeitVon: S.blatt, vorAlt: S.vor, grenzen: [S.vmin, S.max] }); if (w === "eintrag" && !S.aendern) S.max = S.zeitVon === "finger" ? 360 : 1440; if (w === "eintrag" && S.zeitVon === "notiz") { const n = W.notizen.find(n => n.id === S.notizid), e = notizEnde(S); if (n) S.max = weitZurueck(n); S.vmin = e == null ? 0 : JETZT - e + 5; } if (w === "notizende") Object.assign(S, { vor: S.notizende != null ? JETZT - S.notizende : S.vor > 360 ? JETZT - wieDort(S, JETZT - S.vor, JETZT - S.vor + 60) : 0, vmin: 0, max: S.vor - 5 }); if (w === "wert") Object.assign(S, { vor: S.seit || 0, vmin: 0, max: JETZT - TESTBEGINN }); if (w === "abbruch") { const e = eintrag(S.id); Object.assign(S, { vor: S.abVor, vmin: Math.max(0, JETZT - abs(e) - plan(e)[2] * 60), max: JETZT - abs(e) }); } S.blatt = "zeit"; },
  zeitzurueck: () => { if (S.zeitAb != null) S.fest = S.festAlt; delete S.zeitAb; S.vor = S.vorAlt ?? 0; [S.vmin, S.max] = S.grenzen || [0, 360]; S.blatt = S.zeitVon ?? null; S.insulinNeu = null; },
  zeitok: () => {
    // Eine neu gewählte Uhrzeit hat nicht mehr die Sekunden von der ersten Ziffer
    if (S.zeitAb != null && S.vor !== S.vorAlt) S[umFeld(S)] = null;
    delete S.zeitAb;
    const v = S.vor, zl = S.ziel || "eintrag", l = eintrag(S.id);
    if (zl === "eintrag") { if (S.aendern && eintrag(S.aendern).abbruch) S.std = stdNeu(v); S.blatt = S.zeitVon || "eintragen"; return; }
    if (zl === "uhr") { uhrMerken(0, JETZT - v, "Notiert."); return; }
    const ANDERE = "Notiert. Ob du sie umstellst, besprichst du mit deinem Diabetesteam.";
    if (zl === "andere" && S.zurueck === "einrichten") { W.pumpenuhr = { gleich: false, seit: null, abstand: hier(JETZT) - v }; [S.vor, S.vmin, S.max] = [0, 0, 360]; hoch(); return; }      // erster Start: gilt ab Testbeginn
    if (zl === "andere") {
      if (S.zeitVon === "pumpenuhr" || (!IST("uhr_neu") && hier(JETZT) - v !== W.pumpenuhr.abstand)) Object.assign(S, { uhrVor: v, ziel: "andereseit", vor: Math.abs(uhrzeitDiff(hier(JETZT), W.pumpenuhr.abstand)) >= 15 && Math.abs(uhrzeitDiff(hier(JETZT) - v, W.pumpenuhr.abstand)) >= 15 ? 0 : JETZT - (W.pumpenuhr.seit ?? TESTBEGINN), vmin: 0, max: JETZT - TESTBEGINN });
      else uhrMerken(v, JETZT, ANDERE); return; }
    if (zl === "andereseit") { uhrMerken(S.uhrVor, JETZT - v, ANDERE); return; }
    if (zl === "ende") { const vorbei = laufend() !== l; S.frage = { titel: vorbei ? "Endete das damals so?" : "Läuft deine Pumpe wieder normal?", text: `<b>${name(l)}, ${vonBis(abs(l), JETZT - v)}</b><br>${vorbei ? `Das steht im Speicher deiner Pumpe.${uhrAnders(JETZT - v) ? " " + uhrAnders(JETZT - v) : ""}` : "Diese App startet deine Pumpe nicht. Prüfe es am Steuergerät (PDM)."}${(p => p == null ? "" : `<br>${UmVon(p)} hast du den Pod gewechselt. ${l.art === "Pausiert" ? "Lief die Pumpe da schon wieder, geh zurück und wähl diese Zeit." : "Damit war es schon da zu Ende. Stimmt die Uhrzeit?"}`)(neuerPod(abs(l), JETZT - v))}${(u => u ? `<br>Seit ${zeitVon(u[0])} ${u[1]}. ${l.art === "Pausiert" ? "Lief die Pumpe da schon wieder" : "War es damit schon zu Ende"}, geh zurück und wähl diese Zeit.` : "")(neuerPod(abs(l), ende(l)) == null && umgestelltIn(abs(l), JETZT - v))}${l.art === "Pausiert" ? inPauseDosen(abs(l), JETZT - v, "stimmt der Beginn oder das Ende der Pause nicht. Lief sie da schon wieder: zurück und die frühere Zeit wählen. Lief sie da noch: " + (neuGeht(l) ? "Lösch die Pause danach im Verlauf und trag sie mit dem richtigen Beginn neu ein." : ZU_ALT.replace("schreib", "Schreib"))) : ""}`, ja: vorbei ? "Ja, so war es" : "Ja, läuft", nein: "Zurück", stil: "neutral", tu: "laeuft" }; S.frage = mitAnderen(S.frage); return; }
    if (zl === "insulin") { S.frage = { titel: `Ist jetzt ${S.insulinNeu} in deiner Pumpe?`, text: `${S.insulinNeu === W.insulin ? `Bisher notiert: gewechselt ${umVon(W.insulinAlt.at(-1).bis)}. Neu` : `Bisher: ${W.insulin}. Gewechselt`}: ${zeitVon(JETZT - v)}.${schnell(S.insulinNeu) !== schnell(S.insulinNeu === W.insulin ? W.insulinAlt.findLast(a => a.wert !== W.insulin)?.wert ?? W.insulin : W.insulin) ? "<br>Loop rechnet ab dem Wechsel anders." : ""}${wechselt(W.insulinAlt, W.insulin, S.insulinNeu, JETZT - v) ? umstellHinweis(JETZT - v) : ""}`, ja: "Ja, gewechselt", nein: "Zurück", stil: "neutral", tu: "insulin" }; S.frage = mitAnderen(S.frage); return; }
    S.vor = S.vorAlt; [S.vmin, S.max] = S.grenzen; S.blatt = S.zeitVon; if (zl === "wert") S.seit = v; else if (zl === "notizende") S.notizende = JETZT - v; else S.abVor = v;
  },
  // Die Tasten + und - verschieben, was beim Öffnen dastand, und bleiben in dessen Zeitzone. „Jetzt“ und „vor 30 Min.“ zählen von jetzt
  vor: w => {
    const schritt = /^[+-]/.test(w);
    if (S.zeitAb == null) S.festAlt = S.fest;
    S.zeitAb = schritt ? S.zeitAb ?? JETZT - S.vor : JETZT;
    // Liegt die Uhrzeit schon vor der Grenze, weil das Blatt so lange offen war, bleibt sie bei „früher“ stehen und springt nicht nach vorn
    S.vor = schritt ? Math.min(Math.max(S.max, S.vor), Math.max(S.vmin, S.vor + +w)) : +w;
    if (!uhrDerPumpe(S)) wieDort(S, S.zeitAb, JETZT - S.vor);
  },
  fragen: () => {
    if (S.aendern) { const e = eintrag(S.aendern); S.frage = durchgang(() => ({ titel: "Änderung speichern?", text: `<b>${[mitDosis(S) ? z(lies(S.dosis)) + " IE" : "", mitKh(S) ? lies(S.kh) + " g" : ""].filter(Boolean).join(", ")}, ${zeitVon(JETZT - S.vor)} Uhr</b>${istVerz(S) ? `<br>${verzText(lies(S.dosis), lies(S.spaeter), lies(S.std))}` : e.verz && mitDosis(S) ? `<br>Nicht mehr verzögert, alles auf einmal.` : ""}${abbruchHinweis(S)}${mitDosis(S) && !e.pen ? inPause(JETZT - S.vor, "ändere den Eintrag danach") + nullFrage(JETZT - S.vor) : ""}${verstopftDanach(S)}${mitKh(S) && (S.tempo !== (e.tempo || "normal") || S.essvor !== (e.essvor || 0)) ? `<br>Essen wirkt ${essText(S)}` : ""}${S.art === "Nur Essen" && S.hypo !== !!e.hypo ? `<br>Gegen Unterzucker: ${S.hypo ? "ja" : "nein"}` : ""}${!mitDosis(S) && e.du ? `<br><b>${z(e.du)} IE werden aus dem Eintrag entfernt.</b>` : ""}${!mitKh(S) && e.g ? `<br><b>${e.g} g Essen werden aus dem Eintrag entfernt.</b>` : ""}${essenBeimAendern(S, e)}${passtNichtMehr(S, e) ? "<br>Für diesen Eintrag gibt es danach keinen Vergleich mehr." : ""}`, ja: "Speichern", nein: "Zurück", stil: "neutral", tu: "aendern" })); }
    else if (S.art === "Nur Essen") {
      const l = S.hypo ? [] : nenne(selbesEssen(S.art, lies(S.kh), JETZT - S.vor, S.essvor), lies(S.kh)), x = l[0], schonDa = x ? schonGegessen(l) : "";      // gegen Unterzucker nie fragen, da muss es schnell gehen
      if (lies(S.dosis) || S.pumpe) S.frage = { titel: lies(S.dosis) ? "Ohne Insulin speichern?" : "Nur das Essen speichern?", text: [lies(S.dosis) ? `Du hast auch ${z(lies(S.dosis))} IE getippt. Bei „Nur Essen“ wird die Dosis nicht gespeichert.` : "", x ? `${schonDa} ${warEs(l)} Dann trag es nicht nochmal ein.` : "", S.pumpe ? "<b>Deine Pumpenänderung ist noch nicht notiert.</b>" : ""].filter(Boolean).join("<br>"), ja: lies(S.dosis) ? "Ohne Insulin" : "Nur Essen", nein: "Zurück", stil: "neutral", tu: "nuressen" }; else if (x) S.frage = { titel: "War es dasselbe Essen?", text: `${schonDa} ${l[1] ? "Wenn es eines davon war" : "Wenn ja"}, trag es nicht nochmal ein.`, ja: "Nein, anderes Essen", nein: "Zurück", stil: "neutral", tu: "nuressen" }; else { S.gefragt = undefined; S.frage = { tu: "nuressen" }; TU.ja(); } }
    else S.frage = durchgang(() => rueckfrage(S));
    if (S.frage && S.frage.tu !== "nuressen") S.frage = mitAnderen(S.frage);
  },
  nurEssen: () => { const e = speichere(S); heim(`Gespeichert: ${name(e)}.`); },
  nein: () => { S.frage = null; S.nochmal = false; S.pen = undefined; S.gefragt = undefined; },      // nach „Zurück“ gilt keine alte Antwort und keine alte Rückfrage mehr
  ja: w => {
    const f = S.frage.tu, v = S.vor, tun = S.frage.tun; S.frage = null;
    if (f === "aendern" && eingaben(S) === S.stand) return heim("Nichts geändert.");      // dabei kann auch nichts schiefgehen
    if (["dosis", "nuressen", "aendern", "loeschen", "pumpe", "laeuft", "insulin", "wert", "notizweg"].includes(f) && IST("fehler") && !S.nochmal) return frageGescheitert(f, w);
    if (f === "nochmal") { TU[tun[0]](tun[1]); S.nochmal = false; }
    if (f === "weg") heim();
    if (f === "zurueck") hoch();
    if (f === "nuressen") TU.nurEssen();
    if (f === "notizweg") { const u = umstandVon(W.notizen.find(n => n.id === S.notizid)); if (u) u.geloescht = JETZT; W.notizen = W.notizen.filter(n => n.id !== S.notizid); heim("Notiz gelöscht."); }
    if (f === "favweg") { W.fav = W.fav.filter(x => x.id !== S.favid); TU.inessen(); }
    if (f === "favzurueck") TU.inessen();
    if (f === "bestaetigt") W.ende = 2;
    if (f === "dosis") { const e = speichere(S, (w || S.pen) === "pen"); S = start({ blatt: "vergleich", id: e.id }); if (!rechnet(e)) deckeAuf(); }
    if (f === "aendern") { speichere(S); heim("Geändert."); }
    if (f === "loeschen") { W.geloescht.push({ ...eintrag(S.id), geloescht: JETZT }); W.eintraege = W.eintraege.filter(e => e.id !== S.id); W.eintraege.filter(e => e.finger === S.id && hatZahl(e)).forEach(e => { MERKALT(e); if (e.note) bewerte(e, null); Object.assign(e, { loopDamals: e.loop, loop: null, note: null, gekappt: false, vergleich: "keiner", grund: "finger" }); }); heim("Gelöscht."); }
    if (f === "pumpe") {
      const t = JETZT - v;
      W.eintraege.unshift({ id: ++nr, typ: "Pumpe", zeit: t, eingabe: JETZT, art: S.pumpe, rate: basalNeu(S) && !S.prozent ? lies(S.rate) : undefined, prozent: basalNeu(S) && S.prozent ? lies(S.rate) : undefined, text: basalNeu(S) ? rateText(S) : "", bis: basalNeu(S) ? t + lies(S.dauer) * 60 : null });
      if (S.kh || S.dosis || S.verz && (S.spaeter || S.std)) { S = start({ ...S, ...S.davor, vorPumpe: 0, umPumpe: null, feld: S.davor?.art === "Nur Essen" ? "kh" : "dosis", pumpe: null, rate: "", dauer: "", frisch: true, nochmal: false, pen: undefined }); sagen(`Pumpe notiert. ${{ Korrektur: "Deine Korrektur", "Nur Essen": "Dein Essen" }[S.art] || "Deine Mahlzeit"} ist noch nicht eingetragen.`); } else heim("Notiert.");
    }
    if (f === "laeuft") { const l = eintrag(S.id); if (l.art !== "Pausiert") l.geplant ??= l.bis; l.bis = JETZT - v; l.endeEingabe = JETZT; heim(laufend() ? "Notiert." : "Notiert, die Basalrate läuft wieder normal."); }
    if (f === "insulin") { neuerStand(W.insulinAlt, W.insulin, S.insulinNeu, JETZT - v); W.insulin = S.insulinNeu; heim(`${W.insulin} notiert.`); }
    if (f === "wert") { const alt = W.werteAlt[S.wert] || []; neuerStand(alt, W.werte[S.wert], S.zeilen, JETZT - S.seit); if (alt.length) W.werteAlt[S.wert] = alt; W.werte[S.wert] = S.zeilen; S = start({ ansicht: S.ansicht, blatt: "werteblatt" }); sagen("Wert gespeichert."); }
  },
  laeuft: w => { const l = w ? eintrag(+w) : laufend(), v = Math.max(0, JETZT - ende(l)), vor = JETZT - (neuerPod(abs(l), ende(l)) ?? JETZT - v); spring({ blatt: "zeit", ziel: "ende", id: l.id, zeitVon: null, vorAlt: 0, grenzen: [0, 360], vor, vorStart: vor, vmin: v, max: JETZT - abs(l) }); },
  oeffne: w => auf("eintrag", { id: +w }), note: w => { if (scheitert("note", w)) return; const e = eintrag(S.id); bewerte(e, e.note === w ? null : w); }, fertig: () => heim(),
  abbruch: () => { const e = eintrag(S.id); auf("abbruch", { zurueck: "eintrag", feld: "menge", menge: e.abbruch ? z(e.du) : "", frisch: true, abVor: e.abbruch ? Math.round(JETZT - abs(e) - e.std * 60) : (u => u ? JETZT - u.um : Math.max(0, JETZT - abs(e) - e.std * 60))(ursacheVon(e)) }); wieDort(S, abs(e), abs(e) + Math.round(e.std * 60)); S.standAb = abbruchStand(S); },
  abbruchok: () => { if (eintrag(S.id).abbruch && lies(S.menge) === lies(S.standAb.split("|")[0]) && JETZT - S.abVor === +S.standAb.split("|")[1]) return heim("Nichts geändert."); if (scheitert("abbruchok")) return; const e = eintrag(S.id), m = lies(S.menge), p = plan(e), sofort = p[0] - p[1]; MERKALT(e); Object.assign(e, { geplant: p, du: m, spaeter: Math.max(0, Math.round((m - sofort) * 100) / 100), std: Math.round((JETZT - S.abVor - abs(e)) / 60 * 100) / 100, abbruch: true }); heim(m < p[0] - 1e-9 ? "Gespeichert. Der Rest zählt nicht mehr als abgegeben." : "Gespeichert. Alles zählt als abgegeben."); },
  aendern: () => { const e = eintrag(S.id), v = JETZT - abs(e); S = start({ ansicht: S.ansicht, blatt: "eintragen", aendern: e.id, art: e.typ, kh: e.g ? String(e.g) : "", dosis: e.du ? z(e.du) : "", hypo: !!e.hypo, tempoAuto: !!e.hypo && e.tempo === "schnell", tempo: e.tempo || "normal", essvor: e.essvor || 0, verz: !!e.verz, spaeter: e.verz ? z(e.spaeter) : "", std: e.verz ? z(e.std, 0) : "", vor: v, max: weitZurueck(e), feld: e.du && !e.abbruch ? "dosis" : "kh" }); S.stand = eingaben(S); },
  loeschen: () => { const e = eintrag(S.id); S.frage = { titel: `${e.du ? z(e.du) + " IE" : name(e)} ${vonZeit(abs(e))} löschen?`, text: e.typ === "Pumpe" ? (neuGeht(e) ? "Nur löschen, wenn es diese Umstellung nicht gab, sie doppelt drinsteht oder du sie gleich richtig neu einträgst." : "Nur löschen, wenn es diese Umstellung nicht gab oder sie doppelt drinsteht. Neu eintragen geht nur bis 24 Stunden zurück.") + giltDannWieder(e) : e.typ === "Zucker" ? "Nur löschen, wenn du dich vertippt hast oder der Wert doppelt drinsteht." + (l => l.length ? ` Für die ${l.length > 1 ? "Dosen" : "Dosis"} ${undListe(l.map((x, i) => (i ? zeitVon : vonZeit)(abs(x))))} gibt es dann keinen Vergleich mehr.${nennt("*", l)}` : "")(W.eintraege.filter(x => x.finger === e.id && hatZahl(x)).sort((a, b) => abs(a) - abs(b))) : e.du ? (e.g ? `Nur löschen, wenn der ganze Eintrag doppelt drinsteht oder nicht stimmt. <b>Die ${e.g} g Essen sind dann auch weg.</b> Kam nur das Insulin nicht an? Dann nicht löschen, sondern „Eintrag ändern“ und „Nur Essen“. Insulin abgegeben, aber nicht gegessen? Dann „Eintrag ändern“ und „Korrektur“.` : `Nur löschen, wenn du dieses Insulin nicht bekommen hast${neuGeht(e) ? ", es doppelt drinsteht oder du es gleich richtig neu einträgst" : " oder es doppelt drinsteht"}.`) : "Nur löschen, wenn du es nicht gegessen hast oder es doppelt drinsteht." + (e.hypo || !neuGeht(e) ? "" : " Kam nur Insulin dazu? Dann nicht löschen, sondern das Insulin als „Korrektur“ eintragen."), ja: "Löschen", nein: "Behalten", stil: "rot", tu: "loeschen" }; S.frage = mitAnderen(S.frage); },
  besonders: w => { if (!scheitert("besonders", w)) W.besonders[w] = !W.besonders[w]; }, insulinblatt: () => auf("insulinblatt", { zurueck: null, insulinNeu: null }),
  insulin: w => { if (S.blatt === "einrichten") S.insulin = w; else if (w === W.insulin && !W.insulinAlt.length) S.insulinNeu = null; else { S.insulinNeu = w; if (!w.startsWith("Meins")) Object.assign(S, { blatt: "zeit", ziel: "insulin", zeitVon: "insulinblatt", vorAlt: 0, grenzen: [0, 360], vor: w === W.insulin ? JETZT - W.insulinAlt.at(-1).bis : 0, vmin: 0, max: JETZT - TESTBEGINN }); S.vorStart = S.vor; } },
  wert: w => { auf("wert", { zurueck: S.blatt, wert: w, zeilen: (W.werte[w] || (WDEF[w].art === "bereich" ? [[0, ""], [0, ""]] : [[0, ""]])).map(x => [...x]), feld: "0", frisch: true, seit: null }); S.standWert = JSON.stringify(S.zeilen); },
  zeileneu: () => { const ab = Math.min(1410, S.zeilen.at(-1)[0] + (S.wert === "Basalrate" ? 60 : 360)), n = istBereich(S.wert) ? 2 : 1; for (let i = 0; i < n; i++) S.zeilen.push([ab, ""]); S.feld = String(S.zeilen.length - n); S.frisch = true; }, zeileweg: () => { const n = istBereich(S.wert) ? 2 : 1; S.zeilen.splice(+S.feld - +S.feld % n, n); S.feld = "0"; S.frisch = true; },
  ab: w => { const n = istBereich(S.wert) ? 2 : 1, i = +S.feld - +S.feld % n, neu = Math.min(1410, Math.max(30, S.zeilen[i][0] + +w)); for (let k = i; k < i + n; k++) S.zeilen[k][0] = neu; },
  wertspeichern: () => { S.zeilen = S.zeilen.map(x => [x[0], x[1].replace(/,$/, "")]); const wahl = S.zeilen[+S.feld]; if (WDEF[S.wert].art === "zeiten") S.zeilen.sort((a, b) => a[0] - b[0]); if (istBereich(S.wert)) S.zeilen = paare(S.zeilen).sort((a, b) => a[0][0] - b[0][0]).flat(); S.feld = String(S.zeilen.indexOf(wahl)); if (S.zurueck === "einrichten") { W.werte[S.wert] = S.zeilen; S.blatt = "einrichten"; } else S.frage = { titel: `${S.wert} ändern?`, text: `Bisher: ${wertText(S.wert, W.werte[S.wert])}<br><b>Neu: ${wertText(S.wert, S.zeilen)}</b><br>Gilt seit: ${zeitVon(JETZT - S.seit)}${wiederDavor(W.werteAlt[S.wert] || [], W.werte[S.wert], S.zeilen, JETZT - S.seit).map(x => `<br>Ab ${zeitVon(x.ab)} gilt dann wieder: ${wertText(S.wert, x.wert)}`).join("")}${S.wert === "Basalrate" && wechselt(W.werteAlt[S.wert], W.werte[S.wert], S.zeilen, JETZT - S.seit) ? umstellHinweis(JETZT - S.seit) : ""}`, ja: "Speichern", nein: "Zurück", stil: "neutral", tu: "wert" }; if (S.frage) S.frage = mitAnderen(S.frage); },
  schritt: () => { if (S.schritt < 4) S.schritt++; else { W.insulin = S.insulin || W.insulin; S = start({ blatt: "verbinden", erst: true }); TU.suchen(); } }, schrittzurueck: () => S.schritt--,
  vorbereiten: () => { if (S.blatt === "testende") S.ausEnde = true; S.blatt = "laden"; VORBEREITEN(); }, zu: () => S.blatt = S.ausEnde ? "testende" : null
};
// Texteingabe: merken, ohne das Feld neu zu zeichnen. Was sich dabei sonst im Blatt ändert, wird einzeln nachgetragen: was noch offen ist und die Uhrzeit, denn nach dem Löschen läuft „Jetzt“ wieder mit
T.addEventListener("input", e => { const k = e.target.dataset.eingabe; if (!k) return; S[k] = e.target.value.replace(/\u00a0/g, " "); merkUm(); const notiz = k === "notiztext", [offen, zu] = notiz ? [notizZeile(S), !!notizOffen(S)] : favOffen(S); T.querySelector("[data-offen]").innerHTML = fest(offen); const wann = notiz && T.querySelector('.blatt [data-tu="zeit"][data-w="eintrag"] b'); if (wann) wann.innerHTML = fest(notizWann(S)); T.querySelector(notiz ? "[data-tu=notizok]" : "[data-tu=favok]").disabled = zu; schonGemalt(); GETIPPT(); });
// Schriftgröße umgestellt, Tastatur auf oder zu: nachmessen, damit nichts verdeckt bleibt. Das Maß ist genau so breit, wie die Schrift groß ist
const MASS = document.body.appendChild(Object.assign(document.createElement("i"), { style: "position:absolute;visibility:hidden;width:1rem;height:0" }));
const MESSER = new ResizeObserver(() => { if (!neueGroesse()) return; neuVermessen(); hingerollt = T.querySelector(".blatt.rollt, .rumpf")?.scrollTop ?? null; });
MESSER.observe(T); MESSER.observe(MASS);
// Vom Namen zur Zahl: Die Tastatur des iPhones geht zu, die Ziffern kommen (blur).
// Lag der Finger auf „Ja“, während sich die Rückfrage geändert hat, steht noch die alte da. Dann zählt der Tipp nicht, die neue wird gezeigt
const veraltet = () => {
  if (!faellig || bildTeile(S).frage === GEMALT.frage?.text) return false;
  zeichne();
  sperrBis = performance.now() + 400;
  return true;
};
// frageVon: mit welchem Knopf sich die Rückfrage neu rechnen lässt. Fenster mit „Verstanden“ rechnet niemand neu, sie bleiben stehen
// Nach jedem Bildschirmwechsel kurz taub, damit ein Doppeltipp nicht gleich den nächsten Knopf auslöst
const tippAuf = b => { if (!b || b.disabled || SENDET && !(SENDET.ziffern && BEIM_TIPPEN.includes(b.dataset.tu)) || performance.now() < sperrBis) return; if (b.closest(".frage") && veraltet()) return; if (["feld", "taste"].includes(b.dataset.tu) && document.activeElement?.dataset.eingabe) document.activeElement.blur(); const vorher = schluessel(), frage0 = S.frage, { tu, w } = b.dataset; if (tu === "ja" && S.frage && !S.nochmal && S.frageVon) S.gefragt = { titel: S.frage.titel, text: S.frage.text }; if (tu !== "ja" || !nochmalAnders()) FUEHRE(tu, w); if (S.frage && S.frage !== frage0 && tu !== "ja") S.frageVon = S.frage.ja && S.frage.tu !== "nichts" ? [tu, w] : null; merkUm(); if (schluessel() !== vorher || b.dataset.tu === "note") sperrBis = performance.now() + 400; zeichne(); GETIPPT(); };
T.addEventListener("click", e => { const b = e.target.closest("[data-tu]"); if (!istNachzuegler(b)) tippAuf(b); });

// Ziffern und alles, was bestimmt, wohin sie gehen, hören selbst auf die Finger und warten nicht auf den Klick. Mit zwei Daumen liegt der zweite Finger oft schon, bevor der erste loslässt, und am iPhone kommt dann vielleicht für einen kein Klick
// - Jede Berührung zählt genau einmal, in der Reihenfolge des Aufsetzens: beim Loslassen oder schon, wenn der nächste Finger aufsetzt
// - Wer den Finger wegzieht oder rollt, tippt nicht. Wer ein Blatt, das noch rollt, nur anhält, wählt damit kein Feld
// - VoiceOver und Schaltersteuerung schicken nur Klicks, die zählen wie immer. Käme nach einer Berührung doch noch ihr Klick, zählt er nicht noch einmal: Jede verschluckt höchstens einen, auf denselben Knopf und kurz danach
let TASTEN_SOFORT = true;      // false: wie alle anderen Knöpfe nur auf den Klick
const LIEGEN = new Map();      // je Finger: sein Knopf, wo er aufgesetzt hat, ob er schon gezählt hat
let erledigt = [];      // Berührungen der letzten 0,7 Sekunden, deren Klick nicht mehr zählt
const istNachzuegler = b => {
  erledigt = erledigt.filter(x => performance.now() < x.bis);
  const i = erledigt.findIndex(x => x.b === b);
  if (i >= 0) erledigt.splice(i, 1);
  return i >= 0;
};
// Rollt sie selbst? Wo die Seite von sich aus hinrollt, steht in `hingerollt`
let gerollt = -Infinity;
document.addEventListener("scroll", e => { if (e.target.closest?.(".blatt") && e.target.scrollTop !== hingerollt) gerollt = performance.now(); }, { passive: true, capture: true });
const derselbe = b => b.isConnected ? b : [...T.querySelectorAll(`[data-tu="${b.dataset.tu}"]`)].find(x => x.dataset.w === b.dataset.w);
// Hat sich der Finger kaum bewegt, gilt der Knopf, auf den er aufgesetzt hat, auch wenn sich das Blatt inzwischen verschoben hat. Eine Taste gilt auch, wenn er auf ihr verrutscht
const gemeint = (l, p) => {
  if (Math.hypot(p.clientX - l.x, p.clientY - l.y) <= 10) return derselbe(l.b);
  if (l.b.dataset.tu !== "taste" || performance.now() - gerollt < 100) return null;
  return document.elementFromPoint(p.clientX, p.clientY)?.closest("[data-tu]") === l.b ? l.b : null;
};
const zaehle = (l, p) => {
  if (l.gezaehlt) return;
  const b = gemeint(l, p);
  if (!b) return;
  l.gezaehlt = true;
  tippAuf(b);
};
document.addEventListener("touchstart", e => {
  if (!TASTEN_SOFORT || !e.changedTouches) return;
  const neu = new Set([...e.changedTouches].map(p => p.identifier));
  // Setzt der nächste Finger auf, ist über die davor entschieden. Wer jetzt nicht zählt, weil es seine Taste gerade nicht gibt, zählt auch später nicht, sonst stimmte die Reihenfolge nicht mehr
  for (const p of e.touches) {
    const l = !neu.has(p.identifier) && LIEGEN.get(p.identifier);
    if (!l) continue;
    zaehle(l, p);
    l.gezaehlt = true;
  }
  for (const p of e.changedTouches) {
    p.target.addEventListener("touchend", losgelassen, { passive: false });      // dort und nicht an der Seite: Wird der Teil unter dem Finger ausgetauscht, erfährt es nur noch er
    const b = p.target.closest?.("[data-tu]");
    if (!b || !BEIM_TIPPEN.includes(b.dataset.tu) || b.dataset.tu !== "taste" && performance.now() - gerollt < 100) continue;
    LIEGEN.set(p.identifier, { b, x: p.clientX, y: p.clientY, gezaehlt: false });
  }
}, { passive: true });
function losgelassen(e) {
  if (!e.target.isConnected) fingerWeg(e);
  for (const p of e.changedTouches) {
    const l = LIEGEN.get(p.identifier);
    LIEGEN.delete(p.identifier);
    if (!l) continue;
    zaehle(l, p);
    erledigt.push({ b: l.b, bis: performance.now() + 700 });
    if (e.cancelable) e.preventDefault();      // dann schickt das iPhone keinen Klick mehr hinterher
  }
}
document.addEventListener("touchcancel", e => { for (const p of e.changedTouches) LIEGEN.delete(p.identifier); }, { passive: true });
// Hell oder dunkel, Farben und Foto
const klasse = () => `telefon d-${A.design}${istDunkel() ? " dunkel" : ""}${A.bild ? " bild" : ""}`;
const kleide = () => {
  T.className = klasse();
  document.documentElement.style.setProperty("--bild", A.bild ? `url("${A.bild}")` : "none");
};
nacht.addEventListener("change", () => { ANZIEHEN(); zeichneBald(); });
LOS();
/* Nur in der App, steht hinter regeln.js: Macht aus jeder Aktion den Auftrag an den Kern (bau/bruecke.md, Abschnitt 3), wartet auf die Antwort (3.3 und 4.3)
   und sichert die angefangene Eingabe (6). Was danach dasteht, rechnen die Regeln selbst aus (vorschau). Hier steht keine Regel und kein Satz ein zweites Mal. */

const SEITENFASSUNG = "a527603bfca2";      // setzt bauen.mjs ein
// Diese buchen: Sie haben basis und danach (Vertrag 3.4)
const BUCHT = ["eintrag_anlegen", "eintrag_aendern", "eintrag_abbrechen", "eintrag_loeschen", "bewerten", "pumpe_anlegen", "pumpe_beenden", "pumpe_loeschen", "fingertest_anlegen", "fingertest_loeschen",
  "wert_setzen", "insulin_setzen", "pumpenuhr_setzen", "besonderer_tag", "notiz_anlegen", "notiz_aendern", "notiz_loeschen", "hinweis_weg", "einrichtung_setzen", "einrichtung_fertig", "kevin_bestaetigt"];
// Nur was etwas speichert, geht nach der Rückkehr noch einmal hinüber. Sonst gingen zum Beispiel die iPhone-Einstellungen jedes Mal wieder auf (Vertrag 4.3 Nr. 4)
const SPEICHERT = [...BUCHT, "aussehen_setzen", "foto_entfernen", "lieblingsessen_setzen", "lieblingsessen_loeschen", "notizart_zeigen"];

let BEREIT = false;          // hat sie die Antwort auf ihr eigenes `laden`?
let LADEN = null;            // {nummer, text} dieses `laden`
let LAUFEND = 0;             // die höchste Nummer eines Stands bisher
let FOLGE = 0;               // zählt jede Sicherung
let GESICHERT = "null";      // was zuletzt gesichert wurde
let WARTE = null;            // der eine Auftrag, auf dessen Antwort sie wartet
let GESCHEITERT = null;      // der Auftrag hinter „Nicht gespeichert“
let SCHLECHT = 0;            // wie viele Stände hintereinander nicht passten
let ZULETZT = 0;             // wann der letzte Stand kam
let GEMELDET = "";           // welche kleinen Widersprüche der Kern schon weiß
let RETTET = false;

// ---------- Hinüber ----------
const zumKern = text => window.webkit.messageHandlers.kern.postMessage(text);
const nachricht = (auftrag, nummer, inhalt, mehr) => {
  const jetzt = GENAU();
  return JSON.stringify({ bruecke: 1, auftrag, nummer, jetzt: alsZeitpunkt(jetzt, hier(Math.floor(jetzt))), ...mehr, inhalt });
};
// Ohne Antwort: sichern, gezeichnet, fehler_melden
const schreibe = (auftrag, inhalt) => zumKern(nachricht(auftrag, neueKennung(), inhalt));
const meldeFehler = (ort, text) => schreibe("fehler_melden", { ort: ort.slice(0, 60), text: text.slice(0, 500) });
// Nur Art und Stelle des Fehlers. In der Meldung selbst könnte etwas Getipptes stehen
const fehlerart = e => `${e?.name ?? "Fehler"} ${(String(e?.stack ?? "").match(/:\d+:\d+/g) ?? []).slice(0, 3).join(" ")}`.trim();

// ---------- Kennungen je Blatt ----------
// Zu welchem Blatt gehört, was gerade offen ist? Uhrzeitwahl, „Essen“ und „Lieblingsessen“ gehören zum Blatt darunter
const PUMPENUHR = ["uhr", "andere", "andereseit"];
const GRUPPE = { essen: "eintragen", fav: "eintragen", favliste: "eintragen", arten: "notiz" };
const grundblatt = s => {
  if (s.blatt === "zeit" && PUMPENUHR.includes(s.ziel)) return "pumpenuhr";
  const b = s.blatt === "zeit" ? s.zeitVon ?? s.ziel : s.blatt;
  return GRUPPE[b] ?? b;
};
const blattSchluessel = s => {
  const b = grundblatt(s);
  return [b, b === "eintragen" ? s.aendern : b === "notiz" ? s.notizid : b === "wert" ? s.wert : ["eintrag", "vergleich", "abbruch", "ende"].includes(b) ? s.id : null].join("|");
};
const neuerTeil = mitId => ({ nummer: neueKennung(), id: mitId ? neueKennung() : null });
const LISTEN = ["eintraege", "pumpe", "fingertests", "notizen", "umstaende"];
// So steht es im letzten Stand, mit allen Sekunden
const rohVon = kennung => LISTEN.flatMap(l => STAND.protokoll?.[l] ?? []).find(x => x.id === kennung) ?? null;
// Worauf sich das Blatt bezieht und was beim Öffnen galt (Vertrag 6.1)
const bezugFuer = s => {
  const p = STAND.protokoll;
  const b = grundblatt(s);
  if (b === "wert") return { art: "wert", name: s.wert, beim_oeffnen: { staende: (p?.werte ?? []).filter(x => x.name === s.wert).length } };
  if (b === "insulinblatt" || b === "pumpenuhr") {
    const art = b === "pumpenuhr" ? "pumpenuhr" : "insulin";
    return { art, beim_oeffnen: { staende: (p?.[art] ?? []).length } };
  }
  if (b === "notiz" && s.notizid != null) {
    const n = rohVon(kennungVon(s.notizid));
    const u = n.umstand && rohVon(n.umstand);
    return { art: "notiz", id: n.id, beim_oeffnen: { text: n.text, art: u?.art ?? null, beginn: n.zeit, ende: u?.ende ?? null } };
  }
  const zahl = b === "eintragen" ? s.aendern : ["eintrag", "vergleich", "abbruch", "ende"].includes(b) ? s.id : null;
  if (zahl == null) return null;
  const typ = eintrag(zahl)?.typ;
  const id = kennungVon(zahl);
  if (typ === "Pumpe" || typ === "Zucker") return { art: typ === "Pumpe" ? "pumpe" : "fingertest", id, beim_oeffnen: null };
  // Gerade erst gebucht: Der Eintrag steht noch in keinem Stand
  return { art: "eintrag", id, beim_oeffnen: typ && b !== "vergleich" ? { alte_staende: eintrag(zahl).alteStaende } : null };
};
// Nummer und Kennung entstehen beim Öffnen und bleiben, bis gebucht ist, auch nach „Nicht gespeichert“ und „Zurück“ (Vertrag 3.1)
const versorge = s => {
  const fuer = blattSchluessel(s);
  if (s.teile?.fuer === fuer) return s;
  const b = grundblatt(s);
  const neues = b === "eintragen" && !s.aendern || b === "finger" || b === "notiz" && s.notizid == null;
  s.teile = { fuer, haupt: neuerTeil(neues) };
  if (b === "eintragen" && !s.aendern) s.teile.pumpe = neuerTeil(true);
  if (b === "eintragen") s.teile.lieblingsessen = neuerTeil(true);
  if (b === "notiz") s.teile.umstand = neuerTeil(true);
  s.bezug = bezugFuer(s);
  return s;
};

// ---------- Aus Minuten werden Zeitpunkte ----------
// Eine Zeit aus dem Blatt, mit den Sekunden vom ersten Tippen und dem Abstand ihrer Zeitzone
const zeitpunktAus = (t, s = S) => alsZeitpunkt(genau(t, s), abstandUm(t, s));
const alsZeilen = (name, zeilen) => istBereich(name)
  ? paare(zeilen).map(([von, bis]) => [uhrzeit(von[0]), lies(von[1]), lies(bis[1])])
  : zeilen.map(([um, v]) => [uhrzeit(um), lies(v)]);

// ---------- Welche Aktion wird welcher Auftrag? (Vertrag 3.6) ----------
// p ist der Probelauf: p.W und p.S sind, was die Regeln daraus gemacht hätten. Verschickt wird nur, was sie wirklich angefasst hat
const neueZeile = p => p.W.eintraege.find(e => !eintrag(e.id));
const anlegen = p => {
  const e = neueZeile(p);
  if (!e) return null;
  verbinde(S.teile.haupt.id, e.id);      // damit „Vergleich“ den Eintrag gleich findet
  nr = Math.max(nr, e.id);
  return {
    name: "eintrag_anlegen",
    inhalt: {
      id: S.teile.haupt.id, art: TYP_ZU_ART[e.typ], zeit: zeitpunktAus(e.zeit), gramm: e.g ?? null, tempo: e.tempo ?? null, essen_abstand: e.typ === "Mahlzeit" ? e.essvor || 0 : null, gegen_unterzucker: !!e.hypo,
      dosis: e.du ?? null, womit: e.du == null ? null : e.pen ? "pen" : "pumpe", verzoegert: e.verz ? { spaeter: e.spaeter, dauer_h: e.std } : null
    }
  };
};
const geaendert = p => {
  const alt = eintrag(S.aendern);
  const neu = p.W.eintraege.find(e => e.id === alt.id);
  const x = {};
  if (neu.typ !== alt.typ) x.art = TYP_ZU_ART[neu.typ];
  const zumEssen = alt.typ === "Mahlzeit" && neu.typ === "Nur Essen" && alt.essvor;
  if (zumEssen && neu.zeit === alt.zeit + alt.essvor) x.zeit = alsZeitpunkt(genaueMinute(rohVon(kennungVon(alt.id)).zeit) + alt.essvor, abstandUm(neu.zeit));      // die Sekunden der Dosis bleiben
  else if (zumEssen || neu.zeit !== alt.zeit) x.zeit = zeitpunktAus(neu.zeit);
  if (neu.typ !== "Korrektur") {
    if (neu.g !== alt.g) x.gramm = neu.g;
    if (neu.tempo !== (alt.tempo ?? "normal")) x.tempo = neu.tempo;
  }
  if (neu.typ === "Mahlzeit" && (neu.essvor || 0) !== (alt.essvor || 0)) x.essen_abstand = neu.essvor || 0;
  if (neu.typ === "Nur Essen" && !!neu.hypo !== !!alt.hypo) x.gegen_unterzucker = !!neu.hypo;
  if (neu.typ !== "Nur Essen" && !alt.abbruch) {
    if (neu.du !== alt.du) x.dosis = neu.du;
    if (!!neu.verz !== !!alt.verz || neu.verz && (neu.spaeter !== alt.spaeter || neu.std !== alt.std)) x.verzoegert = neu.verz ? { spaeter: neu.spaeter, dauer_h: neu.std } : null;
  }
  return x;
};
const loeschen = () => {
  const e = eintrag(S.id);
  const id = kennungVon(S.id);
  if (e.typ === "Pumpe") return { name: "pumpe_loeschen", inhalt: { id } };
  if (e.typ === "Zucker") return { name: "fingertest_loeschen", inhalt: { id, angekuendigt: { vergleich_weg: W.eintraege.filter(x => x.finger === S.id && hatZahl(x)).map(x => kennungVon(x.id)) } } };
  return { name: "eintrag_loeschen", inhalt: { id } };
};
const notiz = () => {
  const text = S.notiztext.trim();
  const t = JETZT - S.vor;
  const ende = notizEnde(S);
  const umstand = S.notizart ? { id: S.teile.umstand.id, art: S.notizart, ende: ende == null ? null : alsZeitpunkt(ende, abstandUm(ende)) } : null;
  if (S.notizid == null) return { name: "notiz_anlegen", inhalt: { id: S.teile.haupt.id, zeit: zeitpunktAus(t), seite: S.seite, text, umstand } };
  const n = W.notizen.find(x => x.id === S.notizid);
  const u = umstandVon(n);
  const neu = {};
  if (text !== n.text) neu.text = text;
  if (umstand && t !== n.zeit) neu.zeit = zeitpunktAus(t);
  if (neu.zeit || (umstand?.art ?? null) !== (u?.art ?? null) || umstand && ende !== u.ende) neu.umstand = umstand;
  return { name: "notiz_aendern", inhalt: { id: kennungVon(S.notizid), beim_oeffnen: S.bezug.beim_oeffnen, neu } };
};
const wertSetzen = () => {
  const name = S.wert;
  const ab = JETZT - S.seit;
  const staende = STAND.protokoll.werte.filter(w => w.name === name);
  // Was davor wieder gilt, beginnt mit einem Stand, den es schon gibt. Der Kern vergleicht den Zeitpunkt Zeichen für Zeichen
  const gilt_wieder = wiederDavor(W.werteAlt[name] ?? [], W.werte[name], S.zeilen, ab).map(x => ({ ab: staende.findLast(w => ganzeMinute(w.ab) === x.ab)?.ab ?? zeitpunktAus(x.ab), zeilen: alsZeilen(name, x.wert) }));
  return { name: "wert_setzen", inhalt: { name, ab: zeitpunktAus(ab), zeilen: alsZeilen(name, S.zeilen), angekuendigt: { gilt_wieder } } };
};
const umstellen = p => {
  const e = neueZeile(p);
  return { name: "pumpe_anlegen", teil: "pumpe", inhalt: { id: S.teile.pumpe.id, art: e.art.toLowerCase(), beginn: zeitpunktAus(e.zeit), dauer_h: basalNeu(S) ? lies(S.dauer) : null, rate: e.rate ?? null, prozent: e.prozent ?? null } };
};
// Der Abstand der Pumpenuhr zur Weltzeit steht mit der Antwort fest, auch wenn das iPhone danach springt (Vertrag 6.1)
const pumpenuhrAntwort = () => {
  if (S.ziel === "uhr") return S.uhrAntwort;
  return { um: S.uhrAntwort?.um ?? alsZeitpunkt(GENAU(), hier(JETZT)), abstand: hier(JETZT) - (S.ziel === "andereseit" ? S.uhrVor : S.vor) };
};
const pumpenuhr = p => {
  if (!PUMPENUHR.includes(S.ziel) || p.S.blatt === "zeit") return null;      // eine andere Uhrzeit, oder sie fragt erst noch, seit wann
  const { um, abstand } = pumpenuhrAntwort();
  if (S.zurueck === "einrichten") return { name: "einrichtung_setzen", inhalt: { pumpenuhr: abstand } };
  return { name: "pumpenuhr_setzen", inhalt: { abstand, ab: S.ziel === "andere" ? null : zeitpunktAus(JETZT - S.vor), beantwortet: um, weg: S.zeitVon === "pumpenuhr" ? "einstellungen" : "hinweis" } };
};
const einrichten = inhalt => ({ name: "einrichtung_setzen", inhalt });
// Nach dem „Ja“ auf eine Rückfrage. Hat sich dabei nichts geändert, geht auch nichts hinüber
const NACH_JA = {
  dosis: anlegen, nuressen: anlegen,
  aendern: p => ({ name: "eintrag_aendern", inhalt: { id: kennungVon(S.aendern), beim_oeffnen: S.bezug.beim_oeffnen, neu: geaendert(p), angekuendigt: { vergleich_weg: passtNichtMehr(S, eintrag(S.aendern)) } } }),
  loeschen,
  pumpe: umstellen,
  laeuft: () => ({ name: "pumpe_beenden", inhalt: { id: kennungVon(S.id), ende: zeitpunktAus(JETZT - S.vor) } }),
  wert: wertSetzen,
  insulin: () => ({ name: "insulin_setzen", inhalt: { name: S.insulinNeu, ab: zeitpunktAus(JETZT - S.vor) } }),
  notizweg: () => ({ name: "notiz_loeschen", inhalt: { id: kennungVon(S.notizid) } }),
  bestaetigt: () => ({ name: "kevin_bestaetigt", inhalt: {} }),
  favweg: () => ({ name: "lieblingsessen_loeschen", inhalt: { id: kennungVon(S.favid) } })
};
// Ohne Rückfrage davor. Auch hier geht nur hinüber, was etwas ändert
const SOFORT = {
  fragen: anlegen,      // nur „Nur Essen“ bucht hier schon
  abbruchok: () => ({ name: "eintrag_abbrechen", inhalt: { id: kennungVon(S.id), beim_oeffnen: S.bezug.beim_oeffnen, abgebrochen: zeitpunktAus(JETZT - S.abVor), menge: lies(S.menge) } }),
  note: p => ({ name: "bewerten", inhalt: { id: kennungVon(S.id), note: p.W.eintraege.find(e => e.id === S.id).note } }),      // das Ergebnis, nie „umschalten“
  fingerok: () => ({ name: "fingertest_anlegen", inhalt: { id: S.teile.haupt.id, zeit: zeitpunktAus(JETZT - S.vor), wert: lies(S.finger) } }),
  besonders: (p, w) => ({ name: "besonderer_tag", inhalt: { datum: w, besonders: !!p.W.besonders[w] } }),
  notizok: notiz,
  favok: () => ({ name: "lieblingsessen_setzen", teil: "lieblingsessen", inhalt: { id: kennungVon(S.favid) ?? S.teile.lieblingsessen.id, name: S.favname.trim(), gramm: lies(S.favg), tempo: S.favt } })
};
// Diese gehen auch hinüber, wenn sich in W nichts ändert
const IMMER = {
  zeitok: pumpenuhr,
  pumpenuhr: (p, w) => {
    if (w !== "ja" || p.S.blatt === "zeit") return null;
    const abstand = hier(JETZT);
    if (S.zurueck === "einrichten") return einrichten({ pumpenuhr: abstand });
    return { name: "pumpenuhr_setzen", inhalt: { abstand, ab: null, beantwortet: alsZeitpunkt(GENAU(), abstand), weg: "hinweis" } };
  },
  insulin: (p, w) => S.blatt === "einrichten" ? einrichten({ insulin: w.startsWith("Meins") ? null : w }) : null,
  wertspeichern: p => S.zurueck === "einrichten" ? einrichten({ wert: { name: S.wert, zeilen: alsZeilen(S.wert, p.W.werte[S.wert]) } }) : null,
  schritt: () => S.schritt < 4 ? einrichten({ schritt: S.schritt + 1 }) : { name: "einrichtung_fertig", inhalt: {} },
  schrittzurueck: () => einrichten({ schritt: S.schritt - 1 }),
  hinweisweg: () => ({ name: "hinweis_weg", inhalt: { hinweis: HINWEIS() } })
};
// Ohne Buchung und ohne Probelauf (Vertrag 3.5). Steht `danach` nicht dabei, bleibt das Blatt, wie es ist
const NEBENBEI = {
  aussen: () => ({ name: "aussehen_setzen", inhalt: { aussen: !A.aussen } }),
  modus: w => ({ name: "aussehen_setzen", inhalt: { modus: w } }),
  design: w => ({ name: "aussehen_setzen", inhalt: { design: w } }),
  bildwahl: () => ({ name: "foto_waehlen", inhalt: {} }),
  bildweg: () => ({ name: "foto_entfernen", inhalt: {} }),
  iphone: () => ({ name: "einstellungen_oeffnen", inhalt: {} }),
  suchen: () => ({ name: "sensor_suchen", inhalt: {} }),
  artzeigen: w => ({ name: "notizart_zeigen", inhalt: { art: w, zeigen: W.artenWeg.includes(w) } }),
  vorbereiten: () => {
    const ausEnde = !!S.ausEnde || S.blatt === "testende";
    return { name: "teilen", inhalt: { was: STAND.zustand === "unlesbar" ? "rohdateien" : "daten", aus_ende: ausEnde }, danach: { ...S, ausEnde, blatt: "laden" } };
  },
  zu: () => S.blatt === "laden" ? { name: "teilen_abbrechen", inhalt: {}, danach: { ...S, blatt: S.ausEnde ? "testende" : null } } : null
};
// null heißt: nur die Seite
const auftragZu = (tu, w) => {
  if (NEBENBEI[tu]) return NEBENBEI[tu](w);
  const nochmal = tu === "ja" && S.frage?.tu === "nochmal";
  const immer = IMMER[tu];
  const baue = immer ?? (tu === "ja" ? NACH_JA[S.frage?.tu] : SOFORT[tu]);
  if (!nochmal && !baue) return null;
  // Nur „Nur Essen“ kann hier schon buchen. Alles andere fragt zuerst, und eine Rückfrage zweimal zu rechnen dauert nach 90 Tagen eine halbe Sekunde
  if (tu === "fragen" && (S.aendern || S.art !== "Nur Essen")) return null;
  const p = vorschau(tu, w);
  // „Nochmal speichern“ ohne Rückfrage davor: Zeichen für Zeichen derselbe Auftrag. Neu gerechnet wäre aus „passend“ vielleicht „zurückgenommen“ geworden
  if (nochmal) return { name: S.frage.auftrag.auftrag, inhalt: S.frage.auftrag.inhalt, danach: p.S };
  if (!immer && !p.bucht) return null;
  const a = baue(p, w);
  return a && { ...a, danach: p.S };
};

// ---------- Ein Tipp ----------
// Hat sich der Tag geändert oder kam lange kein Stand? Dann holt sie zuerst einen (Vertrag 4.3)
const warumHolen = () => tagSchluessel(tagHeute()) !== STAND.uhr.heute ? "tag" : Math.abs(Date.now() - ZULETZT) > 3 * 60000 ? "alt" : null;
const holeStand = warum => schicke({ name: "stand_holen", inhalt: { warum } });

function fuehreAus(tu, w) {
  // Ziffern und alles, was bestimmt, wohin sie gehen, zählen immer, denn daran hängt noch keine Entscheidung. Sonst würde aus „45“ eine „5“, wenn der Stand gerade zu alt ist. Geholt wird er beim nächsten anderen Tipp oder vom Takt
  const ziffer = BEIM_TIPPEN.includes(tu);
  if (!BEREIT || WARTE && !(ziffer && WARTE.name === "stand_holen")) return;
  const frage = S.frage;
  stelleUhr();
  if (S.frage !== frage) return;      // Seit dem letzten Bild hat sich die Rückfrage geändert. Sie sieht jetzt zuerst die neue
  const warum = !ziffer && warumHolen();
  if (warum) return holeStand(warum);
  versorge(S);
  if (tu === "zeitok" && !S.vor && !uhrDerPumpe(S)) S[umFeld(S)] ??= GENAU();      // „Übernehmen“ hält „Jetzt“ fest, auch wenn sie sonst nichts getippt hat (Vertrag 6.1)
  const auftrag = auftragZu(tu, w);
  if (auftrag) return schicke({ ...auftrag, tu, w });
  TU[tu](w);
  merkeUhrAntwort(tu, w);
  zeigeSuche();
  versorge(S);
}
// Wann sie gesagt hat, wie spät es an der Pumpe ist, und welcher Abstand das in diesem Moment war
const merkeUhrAntwort = (tu, w) => {
  if (S.blatt !== "zeit" || !PUMPENUHR.includes(S.ziel)) return;
  if (tu === "pumpenuhr" || tu === "vor" && S.ziel === "andere" || tu === "zeitok") S.uhrAntwort = { um: alsZeitpunkt(GENAU(), hier(JETZT)), abstand: S.ziel === "uhr" ? hier(JETZT) : hier(JETZT) - (S.uhrVor ?? S.vor) };
};
// „Suche läuft“ und „Kein Sensor gefunden“ merkt sich die Seite nie selbst (Vertrag 4.3 Nr. 8)
const zeigeSuche = () => {
  if (S.blatt !== "verbinden") return;
  const x = STAND.sensor;
  S.suche = !!x?.suche;
  S.nichtda = !!x?.nicht_gefunden && !["wert", "tief", "hoch", "waermt"].includes(STAND.zucker.zustand);
};

// ---------- Warten ----------
function schicke(a) {
  WARTE = { versuch: 0, ...a, teil: a.teil ?? "haupt", sichtbar: 0, seit: document.visibilityState === "hidden" ? null : performance.now() };
  SENDET = { lange: false, ziffern: a.name === "stand_holen" };      // Während sie nur einen neuen Stand holt, zählen Ziffern weiter
  GESCHEITERT = null;
  // Die Tastatur geht zu, und das Textfeld hält das neue Bild nicht mehr auf
  if (tippt() && a.name !== "stand_holen") document.activeElement.blur();
  if (BUCHT.includes(a.name)) {
    WARTE.nummer = S.teile[WARTE.teil].nummer;
    WARTE.folge = ++FOLGE;
  } else WARTE.nummer = neueKennung();
  if (WARTE.danach) {
    // Was gebucht wird, ist danach verbraucht. Der Rest des Blatts behält seine Nummern
    if (WARTE.danach.teile) WARTE.danach.teile = { ...WARTE.danach.teile, [WARTE.teil]: neuerTeil(!!S.teile[WARTE.teil]?.id) };
    versorge(WARTE.danach);
  }
  W.offen = WARTE.danach ?? null;      // seine Uhrzeiten laufen mit, bis die Antwort da ist (uhrGeht, zoneNeu)
  schickeAb();
  wecke(WARTE);
}
const schickeAb = () => {
  const mehr = {};
  if (BUCHT.includes(WARTE.name)) {
    WARTE.gesichert = WARTE.danach ? umschlag(WARTE.danach) : null;
    mehr.basis = STAND.stand;
    mehr.danach = { folge: WARTE.folge, inhalt: WARTE.gesichert };
  }
  WARTE.text = nachricht(WARTE.name, WARTE.nummer, WARTE.inhalt, mehr);
  zumKern(WARTE.text);
};
// Ab 1 Sekunde steht „Das dauert einen Moment.“ da, nach 15 Sekunden fängt sie von vorn an. Die Zeit im Hintergrund zählt nicht
const gewartet = a => a.sichtbar + (a.seit == null ? 0 : performance.now() - a.seit);
const wecke = a => {
  if (WARTE !== a) return;
  const schon = gewartet(a);
  if (schon >= 15000) return vonVorn();
  if (schon >= 1000 && !SENDET.lange) {
    SENDET.lange = true;
    zeichneBald();
  }
  setTimeout(() => wecke(a), a.seit == null ? 1000 : Math.max(20, (schon < 1000 ? 1000 : 15000) - schon));
};
document.addEventListener("visibilitychange", () => {
  if (!WARTE) return;
  if (document.visibilityState === "hidden") {
    WARTE.sichtbar = gewartet(WARTE);
    WARTE.seit = null;
  } else WARTE.seit ??= performance.now();
});
const warteNichtMehr = () => {
  const a = WARTE;
  WARTE = SENDET = null;
  W.offen = null;
  return a;
};
// Stand, Blatt und Warten vergessen. Bis zur Antwort bleibt das alte Bild stehen und nimmt nichts an
function vonVorn() {
  WARTE = GESCHEITERT = null;
  BEREIT = false;
  SENDET = { lange: true };
  S = start();
  lade();
}
const lade = () => {
  const nummer = neueKennung();
  LADEN = { nummer, text: nachricht("laden", nummer, { seite: SEITENFASSUNG }) };
  zumKern(LADEN.text);
  wartetAufLaden(LADEN, 0);
};
// Bleibt schon die erste Antwort aus, geht dieselbe Nachricht noch einmal hinüber. Eine neue Nummer zählte beim Kern als neuer Versuch, und nach dem dritten legte er die Eingabe weg
const wartetAufLaden = (l, sekunden) => setTimeout(() => {
  if (BEREIT || LADEN !== l) return;
  const sichtbar = sekunden + (document.visibilityState === "hidden" ? 0 : 1);
  if (sichtbar >= 15) zumKern(l.text);
  wartetAufLaden(l, sichtbar % 15);
}, 1000);

// ---------- Herüber ----------
// Der einzige Weg hinein. Die Hülle ruft vomKern mit dem Stand als Text
function vomKern(text) {
  try {
    empfange(JSON.parse(text));
  } catch (e) {
    rette("vomKern", e);
  }
}
window.vomKern = vomKern;

function empfange(n) {
  if (n.laufend <= LAUFEND) return;      // doppelt oder zu spät
  const erste = !BEREIT;
  if (erste && !(n.anlass === "laden" && n.antwort?.nummer === LADEN?.nummer)) {
    // Die Antwort auf das `laden` einer Seite davor ist älter als deren letzter Auftrag. Bei der Rückkehr ging die eigene vielleicht im Hintergrund verloren
    if (n.anlass === "rueckkehr") zumKern(LADEN.text);
    return;
  }
  let neu = null;
  try {
    if (!passtNicht(n)) {
      stelleUhr();
      neu = welt(n, alsZonen(n.uhr.zonen));
    }
  } catch (e) {
    meldeFehler("Stand", fehlerart(e));
  }
  if (!neu) return verwirf(erste);
  if (!erste && STAND.zustand === "unlesbar" && n.zustand !== "unlesbar") {
    LAUFEND = n.laufend;
    return vonVorn();
  }
  const davor = schluessel();
  const hatGerechnet = S.blatt === "vergleich" && !!eintrag(S.id) && rechnet(eintrag(S.id));
  uebernimm(n, neu);
  if (erste) {
    BEREIT = true;
    SENDET = null;
    stelleHer(n.sicherung);
  } else {
    pruefeAntwort(n);
    if (n.ereignis) meldeEreignis(n.ereignis);
  }
  if (n.zustand === "einrichtung") bleibInEinrichtung();
  if (n.zustand === "unlesbar" && S.blatt && !["laden", "kaputt"].includes(S.blatt)) S = start();
  if (n.anlass === "rueckkehr" && !WARTE && !S.frage && S.blatt && unberuehrt(S)) S = start({ ansicht: S.ansicht });
  zeigeSuche();
  const e = S.blatt === "vergleich" && eintrag(S.id);
  const decktAuf = !!e && !rechnet(e) && !S.offen && (hatGerechnet || davor !== schluessel());
  if (davor !== schluessel()) {
    // Neuer Bildschirm nach ihrem eigenen Tipp. Gleich malen, danach sind die Knöpfe kurz taub
    sperrBis = performance.now() + 400;
    zeichne();
  } else zeichneBald();
  if (decktAuf) deckeAuf();
  sichere();
  RETTET = false;
  requestAnimationFrame(() => schreibe("gezeichnet", { laufend: n.laufend, ok: true, zeichen: T.textContent.trim().length }));
}
const uebernimm = (n, neu) => {
  // Solange etwas gesetzt ist, rechnet niemand die offene Rückfrage neu. Sonst käme bei Uhr und Zeitzone schon ein halber Stand heraus
  const wartet = SENDET;
  SENDET ??= { lange: false };
  const zonen = alsZonen(n.uhr.zonen);
  if (JSON.stringify(zonen) !== JSON.stringify(ZONEN)) zoneNeu(zonen);
  STAND = n;
  LAUFEND = n.laufend;
  ZULETZT = Date.now();
  SCHLECHT = 0;
  FOLGE = Math.max(FOLGE, n.sicherung.folge);
  TESTBEGINN = n.test_beginn == null ? JETZT : ganzeMinute(n.test_beginn);
  FEST.clear();
  neu.fest.forEach((abstand, t) => FEST.set(t, abstand));
  W = neu.W;
  W.offen = (WARTE ?? GESCHEITERT)?.danach ?? null;
  uebernimmAussehen(n.eigenes);
  SENDET = wartet;
  const w = widersprueche(n).join(", ");
  if (w && w !== GEMELDET) meldeFehler("Stand", w);
  GEMELDET = w;
};
const verwirf = erste => {
  SCHLECHT++;
  if (SCHLECHT > 1) schreibe("gezeichnet", { laufend: Math.max(1, LAUFEND), ok: false, zeichen: 0 });
  else if (erste) zumKern(LADEN.text);
  else if (!WARTE) holeStand("passt_nicht");
};
const pruefeAntwort = n => {
  const a = n.antwort;
  if (WARTE && a?.nummer === WARTE.nummer) return verarbeite(a);
  if (WARTE && n.anlass === "rueckkehr") {
    // Vielleicht ist er schon gebucht. Darum dieselbe Nachricht, Zeichen für Zeichen: Der Kern sieht die Nummer vor der Standnummer
    if (SPEICHERT.includes(WARTE.name)) zumKern(WARTE.text); else warteNichtMehr();
    return;
  }
  if (WARTE) return;
  if (GESCHEITERT && S.nochmal && S.frage && a?.ok && a.nummer === GESCHEITERT.nummer) {
    // Er lag zweimal in der Reihe, der zweite hat gebucht
    const g = GESCHEITERT;
    GESCHEITERT = null;
    zeigeDanach(g);
    return sichere(true);
  }
  frageNeu(S);
};
const zeigeDanach = a => {
  if (!a.danach) return;
  const { meldung, ...s } = a.danach;
  S = { ...s, meldung: "" };
  if (meldung) sagen(meldung);      // die 3 Sekunden zählen ab jetzt, nicht ab dem Tipp
};
const neueDosis = a => a.name === "eintrag_anlegen" && !!a.inhalt.dosis;
const weiseAb = a => {
  Object.assign(S, { nochmal: false, pen: undefined, frageVon: null });
  abgelehnt(neueDosis(a));
};
const verarbeite = a => {
  const w = warteNichtMehr();
  if (a.ok) {
    zeigeDanach(w);
    if (!BUCHT.includes(w.name)) return;
    GESICHERT = ohneUm(w.gesichert);
    // Dann steht `danach` nicht auf der Platte, dort liegt noch die erledigte Rückfrage (Vertrag 4.3 Nr. 4)
    if (w.name === "kevin_bestaetigt" || !a.geschrieben && !a.schon_gebucht) sichere(true);
    return;
  }
  switch (a.grund) {
    case "veraltet": return wiederhole(w);
    case "speichern": return a.was ? weiseAb(w) : liessSichNichtSpeichern(w);
    case "nummer_vergeben": return schonDa(a.was && ZAHL_ZU.get(a.was));
    case "gibt_es_schon": return schonDa(ZAHL_ZU.get(w.inhalt.id));
    case "gibt_es_nicht":
    case "passt_nicht": return nichtMehrSo();
    case "ankuendigung": {
      const frage = S.frage;
      frageNeu(S);
      if (S.frage !== frage) return;
      weiseAb(w);
      return meldeFehler(w.name, "Ankündigung anders, Rückfrage gleich");
    }
    case "zu_alt": return zuAlt();
    case "beschaeftigt": return zeigeDanach(w);
    default: return weiseAb(w);
  }
};
const liessSichNichtSpeichern = w => {
  const f = S.frage?.tu;
  // „Nochmal speichern“ sagt nicht noch einmal, ob es der Pen war. Scheitert auch das, gilt weiter die Antwort von vorhin
  if (w.tu === "ja" && f && f !== "nochmal") frageGescheitert(f, w.w ?? S.pen);
  else {
    nichtGespeichert(f === "nochmal" ? S.frage.tun : [w.tu, w.w]);
    S.frage.auftrag = { auftrag: w.name, inhalt: w.inhalt };
  }
  GESCHEITERT = w;
  W.offen = w.danach ?? null;
};
// Kommt Wort für Wort dieselbe Rückfrage heraus, geht derselbe Auftrag mit neuer Standnummer hinüber, höchstens zweimal (Vertrag 3.3)
const wiederhole = w => {
  if (S.nochmal) {
    if (nochmalAnders()) return;
  } else {
    const frage = S.frage;
    frageNeu(S);
    if (S.frage !== frage) return;
  }
  if (w.versuch < 2) {
    const a = auftragZu(w.tu, w.w);
    if (a) return schicke({ ...a, tu: w.tu, w: w.w, versuch: w.versuch + 1 });
  }
  weiseAb(w);
  meldeFehler(w.name, "dreimal veraltet");
};
const zuAlt = () => {
  Object.assign(S, { nochmal: false, pen: undefined, frageVon: null, frage: null });
  if (S.art === "Pumpe" && S.pumpe === "Pausiert" && S.blatt === "eintragen") {
    TU.zeit("eintrag");
    S.vor = S.max;
    return;
  }
  // Der Satz für dieses Blatt steht schon in den Regeln, dort am Rand der Uhrzeitwahl
  abgelehnt(false);
  S.frage.text = amRand({ ...S, vor: 1, max: 1, zeitVon: S.blatt }).trim();
};
const meldeEreignis = e => {
  if (e.art === "sensor") return gesucht(e.ergebnis === "verbunden", e.erst);
  if (e.art === "foto") {
    if (e.ergebnis === "geht_nicht") sagen("Dieses Bild lässt sich hier nicht öffnen.");
    return;
  }
  // Teilen: Das Menü macht iOS. Ist es offen, liegt darunter wieder, was davor da war
  if (S.blatt === "laden") S.blatt = e.ergebnis === "kaputt" ? "kaputt" : S.ausEnde ? "testende" : null;
  if (S.blatt && S.blatt !== "testende") return;
  if (e.ergebnis === "gesendet") sagen(`An ${e.mit} übergeben.`);
  if (e.ergebnis === "nur_gesichert") sagen("Nur auf deinem iPhone gespeichert, Kevin hat sie noch nicht.");
  if (e.ergebnis === "anderes_ziel") sagen("Bitte per AirDrop oder Nachrichten schicken.");
};
// Bis sie fertig ist, gibt es nur die Einrichtung. Der Schritt steht im Protokoll
const bleibInEinrichtung = () => {
  const x = STAND.einrichtung;
  if (S.blatt !== "einrichten" && S.zurueck !== "einrichten") S = start({ blatt: "einrichten" });
  S.schritt = x.schritt;
  // Dass sie „Meins steht nicht hier“ getippt hat, weiß nur die Seite (Vertrag 3.6)
  if (x.insulin || !S.insulin?.startsWith("Meins")) S.insulin = x.insulin;
};

// ---------- Die angefangene Eingabe (Vertrag 6) ----------
const NICHT_WIEDER = ["laden", "teilen", "kaputt", "verbinden", "einrichten"];
// Name in der Sicherung -> Name in S. Die ganze Liste steht in bau/beispiele/blattfelder.json
const GLEICH = {
  kh: "kh", dosis: "dosis", spaeter: "spaeter", std: "std", verz: "verz", rate: "rate", dauer: "dauer", prozent: "prozent", umstellung: "pumpe", hypo: "hypo", tempo: "tempo", essen_abstand: "essvor", art: "art", feld: "feld",
  frisch: "frisch", finger: "finger", notiztext: "notiztext", notizart: "notizart", favname: "favname", favg: "favg", menge: "menge", seite: "seite"
};
const blattDarunter = s => s.blatt === "zeit" ? s.zeitVon : s.blatt;
const zeitplatz = s => {
  const b = blattDarunter(s);
  if (["eintragen", "essen", "fav", "favliste"].includes(b)) return s.art === "Pumpe" ? "pumpe_zeit" : "zeit";
  return b === "finger" ? "gemessen" : ["notiz", "arten"].includes(b) ? "notiz_beginn" : null;
};
const ohneUm = inhalt => JSON.stringify(inhalt && { ...inhalt, um: null });

const zeitenFuer = s => {
  const fest = festesFeld(s);
  const Z = {};
  // Läuft „Jetzt“ noch mit, heißt es null. Sonst der Zeitpunkt, mit den Sekunden des Teils, zu dem er gehört
  const vor = (v, feld, um = null) => typeof v !== "number" || !fest(feld, v) ? null : alsZeitpunkt(um != null && Math.floor(um) === JETZT - v ? um : JETZT - v, abstandUm(JETZT - v, s));
  const platz = zeitplatz(s);
  const offen = s.blatt === "zeit";
  const um = platz === "pumpe_zeit" ? s.umPumpe : s.um;
  if (platz) Z[platz] = offen ? vor(s.vorAlt, "vorAlt", um) : vor(s.vor, "vor", um);
  if (platz !== "pumpe_zeit" && s.vorPumpe != null && platz === "zeit") Z.pumpe_zeit = vor(s.vorPumpe, "vorPumpe", s.umPumpe);
  if (offen && !uhrDerPumpe(s)) {
    Z.im_zeitblatt = vor(s.vor, "vor", um);
    if (s.vorStart != null) Z.beim_oeffnen = vor(s.vorStart, "vorStart");
  }
  if (s.mahl) {
    Z.dosis_zeit = vor(s.mahl.vor, "mahl.vor", s.um);
    Z.essen_zeit_vorher = vor(s.mahl.nur, "mahl.nur");
  }
  if (s.davor) Z.zeit_unter_pumpe = vor(s.davor.vor, "davor.vor", s.um);
  if (s.abVor != null) Z.abgebrochen = vor(s.abVor, "abVor");
  if (s.standAb) {
    const t = +s.standAb.split("|")[1];
    Z.beim_oeffnen = alsZeitpunkt(t, abstandUm(t, s));
  }
  if (s.wert) Z.gilt_seit = s.seit == null ? null : vor(s.seit, "seit", s.um);
  if (["notiz", "arten"].includes(blattDarunter(s))) Z.notiz_ende = s.notizende == null ? null : alsZeitpunkt(s.notizende, abstandUm(s.notizende, s));
  if (offen && PUMPENUHR.includes(s.ziel) && s.uhrAntwort) Z.uhr_beantwortet = s.uhrAntwort.um;
  return Z;
};
const felderFuer = s => {
  const F = {};
  for (const [name, feld] of Object.entries(GLEICH)) if (s[feld] !== undefined) F[name] = s[feld];
  F.tempo_von_selbst = !!s.tempoAuto;
  F.hypo_war = s.hypoWar || null;
  if (s.feldAlt) F.feld_vorher = s.feldAlt;
  if (s.essAlt) F.essen_vorher = { tempo: s.essAlt[0], essen_abstand: s.essAlt[1], tempo_von_selbst: !!s.essAlt[2] };
  if (s.mahl) F.dosis_essen_abstand = s.mahl.essvor;
  if (s.davor) F.art_unter_pumpe = s.davor.art;
  if (s.favt) F.favtempo = s.favt;
  if (s.favid !== undefined) F.favid = s.favid == null ? null : kennungVon(s.favid);
  if (s.zeilen) F.zeilen = s.zeilen.map(([um, v]) => [uhrzeit(um), v]);
  if (s.insulinNeu !== undefined) F.insulin_neu = s.insulinNeu;
  if (s.danach) F.danach = { blatt: s.danach.blatt, id: kennungVon(s.danach.id) };
  if (s.blatt === "zeit") {
    F.zeit_ziel = s.ziel;
    if (s.zeitVon) F.darunter = s.zeitVon;
    if (uhrDerPumpe(s)) {
      F.pumpe_abstand = hier(JETZT) - s.vor;
      F.pumpe_abstand_beim_oeffnen = hier(JETZT) - s.vorStart;
    }
    if (s.ziel === "andereseit") F.pumpe_abstand = hier(JETZT) - s.uhrVor;
    if (s.ziel === "uhr" && s.uhrAntwort) F.pumpe_abstand = s.uhrAntwort.abstand;
  }
  return F;
};
const frageFuer = s => {
  const f = s.frage;
  // S4 hat keinen Knopf, der etwas tut. Nach einem Neustart steht darum nur das Blatt da
  if (!f?.ja) return null;
  const gemeint = s.nochmal && f.tu !== "nochmal" && s.gefragt || f;
  return { tu: f.tu, womit: s.pen ?? null, nicht_gespeichert: !!s.nochmal, tun: f.tu === "nochmal" ? f.auftrag : null, titel: gemeint.titel ?? null, text: gemeint.text == null ? null : ohneMerker(gemeint.text) };
};
// Was gesichert wird. null: Es ist nichts offen, oder das Blatt ist leer
const umschlag = s => {
  const frage = frageFuer(s);
  if (!frage && (!s.blatt || NICHT_WIEDER.includes(s.blatt) || unberuehrt(s))) return null;
  versorge(s);
  const { haupt, pumpe, umstand, lieblingsessen } = s.teile;
  const teile = [{ teil: "haupt", ...haupt }];
  if (pumpe) teile.push({ teil: "pumpe", ...pumpe });
  if (umstand) teile.push({ teil: "umstand", ...umstand });
  if (lieblingsessen && s.blatt === "fav" && s.favid == null) teile.push({ teil: "lieblingsessen", ...lieblingsessen });
  const jetzt = GENAU();
  return {
    version: 1, um: alsZeitpunkt(jetzt, hier(Math.floor(jetzt))), ansicht: s.ansicht, blatt: NICHT_WIEDER.includes(s.blatt) ? null : s.blatt,
    teile, bezug: s.bezug, frage, zeiten: zeitenFuer(s), felder: felderFuer(s)
  };
};
function sichere(immer) {
  if (!BEREIT || WARTE && WARTE.name !== "stand_holen" || STAND.zustand === "unlesbar") return;      // Holt sie nur einen Stand, tippt sie weiter, und das muss auch gesichert sein (Vertrag 4.3)
  const inhalt = umschlag(S);
  if (!immer && ohneUm(inhalt) === GESICHERT) return;
  GESICHERT = ohneUm(inhalt);
  schreibe("sichern", { folge: ++FOLGE, inhalt });
}

// ---------- Nach einem Neustart ----------
// Mit welchem Knopf sich die Rückfrage neu rechnen lässt (blattfelder.json, rueckfrage_kommt_von)
const KOMMT_VON = {
  dosis: "fragen", nuressen: "fragen", aendern: "fragen", pumpe: "fragen", laeuft: "zeitok", insulin: "zeitok", loeschen: "loeschen", wert: "wertspeichern", notizweg: "notizweg", favweg: "favweg", bestaetigt: "bestaetigt",
  weg: "abbrechen", zurueck: "blattzurueck", favzurueck: "zuessen"
};
// Welche Aktion diesen Auftrag geschickt hat, für „Nochmal speichern“ ohne Rückfrage davor
const AKTION_ZU = {
  fingertest_anlegen: () => ["fingerok"], notiz_anlegen: () => ["notizok"], notiz_aendern: () => ["notizok"], eintrag_abbrechen: () => ["abbruchok"], bewerten: i => ["note", i.note], besonderer_tag: i => ["besonders", i.datum],
  hinweis_weg: () => ["hinweisweg"], lieblingsessen_setzen: () => ["favok"], notizart_zeigen: i => ["artzeigen", i.art],
  einrichtung_setzen: i => i.wert ? ["wertspeichern"] : "pumpenuhr" in i ? S.blatt === "zeit" ? ["zeitok"] : ["pumpenuhr", "ja"] : null,      // Schritt und Insulin stehen im Protokoll, dort gibt es nichts nachzuholen
  aussehen_setzen: i => Object.entries(i)[0], foto_entfernen: () => ["bildweg"], eintrag_anlegen: () => ["fragen"],
  pumpenuhr_setzen: i => i.ab === null && i.abstand === versatzAus(i.beantwortet) ? ["pumpenuhr", "ja"] : ["zeitok"]
};
function stelleHer(sicherung) {
  S = start();
  GESICHERT = "null";
  const i = sicherung.inhalt;
  if (!i) return;
  try {
    fuelle(i, sicherung.erledigt);
    versorge(S);
    bildTeile(S);
    GESICHERT = sicherung.erledigt.length ? "" : ohneUm(umschlag(S));
  } catch (e) {
    meldeFehler("Sicherung", fehlerart(e));
    S = start();
    schicke({ name: "sicherung_verwerfen", inhalt: { folge: sicherung.folge, warum: "feld" } });
  }
}
const fuelle = (i, erledigt) => {
  const { zeiten: Z, felder: F, bezug: b } = i;
  const ziel = F.zeit_ziel;
  const unten = i.blatt === "zeit" ? F.darunter ?? null : i.blatt;
  const vor = text => text == null ? 0 : JETZT - ganzeMinute(text);
  // Eine gewählte Uhrzeit ist die volle Minute, sie hat keine eigenen Sekunden
  const sekunden = text => {
    const t = text == null ? NaN : genaueMinute(text);
    return t - Math.floor(t) > 1e-6 ? t : null;
  };
  const zahl = b?.id ? ZAHL_ZU.get(b.id) : null;
  if (b?.id && !zahl) throw Error("Bezug fehlt");
  // Die Uhrzeit, die im Blatt zu sehen ist, muss dastehen, auch als null. Sonst würde daraus still „Jetzt“ (Vertrag 6.1)
  const sichtbar = i.blatt === "zeit" ? ziel === "andere" ? null : "im_zeitblatt" : unten === "wert" ? "gilt_seit" : unten === "abbruch" ? "abgebrochen" : zeitplatz({ blatt: unten, art: F.art });
  if (sichtbar && !(sichtbar in Z)) throw Error("Uhrzeit fehlt");

  S = start({ ansicht: i.ansicht, blatt: unten });
  // Verglichen wird mit dem, was sonst gälte. Das ist nicht immer die jetzige Zeitzone: In derselben Minute kann ein Eintrag aus einer anderen liegen
  const eigene = {};
  for (const text of Object.values(Z)) if (text && versatzAus(text) !== abstandUm(ganzeMinute(text), null)) eigene[ganzeMinute(text)] = versatzAus(text);
  const mitZeitzonen = () => { if (Object.keys(eigene).length) S.fest = { ...S.fest, ...eigene }; };
  mitZeitzonen();
  if (b?.art === "eintrag" && ["eintragen", "essen", "fav", "favliste"].includes(unten)) {
    S.id = zahl;
    TU.aendern();
    S.blatt = unten;
  } else if (["eintrag", "pumpe", "fingertest"].includes(b?.art)) S.id = zahl;
  if (unten === "abbruch") {
    S.blatt = "eintrag";
    TU.abbruch();
    S.standAb = S.standAb.split("|")[0] + "|" + ganzeMinute(Z.beim_oeffnen);
  }
  if (unten === "wert") {
    S.blatt = STAND.einrichtung ? "einrichten" : "werteblatt";
    TU.wert(b.name);
  }
  if (b?.art === "notiz") {
    TU.notizoeffne(String(zahl));
    S.blatt = unten;
  }
  if (unten === "arten") S.zurueck = "notiz";
  if (unten === "pumpenuhr" && STAND.einrichtung) S.zurueck = "einrichten";
  for (const [name, feld] of Object.entries({ ...GLEICH, tempo_von_selbst: "tempoAuto", feld_vorher: "feldAlt", favtempo: "favt", insulin_neu: "insulinNeu" })) if (F[name] !== undefined) S[feld] = F[name];
  S.hypoWar = F.hypo_war ?? false;
  if (F.essen_vorher) S.essAlt = [F.essen_vorher.tempo, F.essen_vorher.essen_abstand, F.essen_vorher.tempo_von_selbst];
  if (F.zeilen) S.zeilen = F.zeilen.map(([um, v]) => [minuteDesTages(um), v]);
  if (F.danach) {
    if (!ZAHL_ZU.has(F.danach.id)) throw Error("Eintrag darunter fehlt");
    S.danach = { blatt: F.danach.blatt, id: ZAHL_ZU.get(F.danach.id), offen: true };
  }
  if (F.favid !== undefined) S.favid = F.favid && zahlVon(F.favid);
  if (unten === "fav") {
    const f = W.fav.find(x => x.id === S.favid);
    if (S.favid && !f) throw Error("Lieblingsessen fehlt");
    S.favAlt = favStand(f ? { favname: f.n, favg: String(f.g), favt: f.t } : { favname: "", favg: S.kh || "", favt: S.tempo });
  }
  if (Z.dosis_zeit !== undefined) S.mahl = { vor: vor(Z.dosis_zeit), essvor: F.dosis_essen_abstand, nur: vor(Z.essen_zeit_vorher) };
  if (Z.zeit_unter_pumpe !== undefined) S.davor = { art: F.art_unter_pumpe, vor: vor(Z.zeit_unter_pumpe) };
  if (Z.pumpe_zeit !== undefined) {
    S.vorPumpe = vor(Z.pumpe_zeit);
    S.umPumpe = sekunden(Z.pumpe_zeit);
  }
  if (Z.abgebrochen) S.abVor = vor(Z.abgebrochen);
  if (Z.gilt_seit !== undefined) S.seit = Z.gilt_seit && vor(Z.gilt_seit);
  if (Z.notiz_ende !== undefined) S.notizende = Z.notiz_ende && ganzeMinute(Z.notiz_ende);
  const platz = zeitplatz({ ...S, blatt: unten });
  if (platz && Z[platz] !== undefined) S.vor = vor(Z[platz]);
  if (i.blatt === "zeit") fuelleUhrzeitwahl(i, ziel, zahl, vor);
  S.um = sekunden(Z.dosis_zeit) ?? sekunden(Z.zeit_unter_pumpe) ?? sekunden(Z.zeit ?? Z.gemessen ?? Z.notiz_beginn ?? Z.gilt_seit) ?? (platz === "pumpe_zeit" ? null : sekunden(Z.im_zeitblatt));
  S.meldung = "";
  mitZeitzonen();
  // Nummern und Kennungen von damals, damit ein zweites „Ja“ nie zweimal bucht
  const teile = Object.fromEntries(i.teile.map(({ teil, nummer, id }) => [teil, { nummer, id }]));
  versorge(S);
  S.teile = { ...S.teile, ...teile };
  if (b) S.bezug = b;
  leereErledigtes(erledigt);
  if (i.frage && !(i.frage.tu === "pumpe" && erledigt.includes("pumpe"))) fuelleRueckfrage(i.frage);
};
const fuelleUhrzeitwahl = (i, ziel, zahl, vor) => {
  const { zeiten: Z, felder: F } = i;
  if (["eintrag", "notizende", "wert", "abbruch"].includes(ziel)) TU.zeit(ziel);
  if (ziel === "ende") TU.laeuft(String(zahl));
  if (ziel === "insulin") {
    S.blatt = "insulinblatt";
    TU.insulin(F.insulin_neu);
  }
  if (PUMPENUHR.includes(ziel)) {
    if (STAND.einrichtung) S.zurueck = "einrichten";
    // Die Regeln machen diese Blätter beim Tippen auf. Hier zählt, was sie damals gesagt hat, nicht was sie jetzt sagen würde
    Object.assign(S, { blatt: "zeit", ziel, zeitVon: F.darunter ?? null, vorAlt: 0, grenzen: [0, 360], vmin: ziel === "andere" ? -720 : 0, max: ziel === "andere" ? 720 : JETZT - TESTBEGINN });
    S.uhrAntwort = Z.uhr_beantwortet ? { um: Z.uhr_beantwortet, abstand: F.pumpe_abstand } : undefined;
  }
  S.zeitVon = F.darunter ?? null;
  if (ziel === "andere") Object.assign(S, { vor: hier(JETZT) - F.pumpe_abstand, vorStart: hier(JETZT) - F.pumpe_abstand_beim_oeffnen });
  else {
    S.vor = vor(Z.im_zeitblatt);
    if (Z.beim_oeffnen && ziel !== "abbruch") S.vorStart = vor(Z.beim_oeffnen);
  }
  if (ziel === "andereseit") S.uhrVor = hier(JETZT) - F.pumpe_abstand;
  S.ansicht = i.ansicht;
};
// Dieser Teil ist schon gespeichert. Nur er wird leer und bekommt eine neue Kennung (Vertrag 6.3)
const leereErledigtes = erledigt => {
  if (erledigt.includes("pumpe")) {
    if (S.art === "Pumpe") {
      const davor = S.davor ?? { art: "Mahlzeit", vor: 0 };
      Object.assign(S, { ...davor, feld: davor.art === "Nur Essen" ? "kh" : "dosis", frisch: true });
    }
    Object.assign(S, { pumpe: null, rate: "", dauer: "", vorPumpe: 0, umPumpe: null });
    S.teile.pumpe = neuerTeil(true);
  }
  if (erledigt.includes("umstand")) {
    Object.assign(S, { notizart: null, notizende: null });
    S.teile.umstand = neuerTeil(true);
  }
  if (erledigt.includes("lieblingsessen")) {
    TU.inessen();
    S.teile.lieblingsessen = neuerTeil(true);
  }
};
const fuelleRueckfrage = f => {
  if (f.womit) S.pen = f.womit;
  if (f.tu === "nochmal") {
    const aktion = AKTION_ZU[f.tun.auftrag]?.(f.tun.inhalt);
    if (!aktion) return;
    nichtGespeichert(aktion);
    S.frage.auftrag = f.tun;
    return;
  }
  const von = KOMMT_VON[f.tu];
  if (!von) {
    // Fenster mit „Verstanden“: Ihren Text kann danach niemand mehr ausrechnen
    S.frage = { titel: f.titel, text: f.text, ja: "Verstanden", nein: "Schließen", stil: "neutral", tu: f.tu };
    return;
  }
  S.frageVon = [von, undefined];
  S.gefragt = { titel: f.titel, text: f.text };
  if (f.nicht_gespeichert) return frageGescheitert(f.tu, f.womit ?? undefined);
  S.frage = { titel: f.titel, text: f.text, ja: "", tu: f.tu };
  const neu = nochmalGefragt(S);
  // Ist sie Wort für Wort dieselbe, steht sie einfach wieder da. Sonst die neue, mit dem Satz dazu
  S.frage = neu && (gleicheFrage(neu, f) ? neu : { ...neu, neu: true });
  if (!neu) {
    S.frageVon = null;
    sagen(SATZ.geaendert);
  }
};

// ---------- Uhr und Notfall ----------
const stelleUhr = () => uhrGeht(Math.floor(GENAU()));
// Jede halbe Minute rechnet sie selbst nach: „vor 2 Min.“, „– –“ ab 15 Minuten, ein neuer Tag. Wartet sie auf eine Antwort, holt sie nichts (Vertrag 4.3)
const takt = () => {
  setTimeout(takt, 30000 - Date.now() % 30000 + 5);
  if (!BEREIT) return;
  stelleUhr();
  const warum = !WARTE && document.visibilityState !== "hidden" && warumHolen();
  if (warum) holeStand(warum);
  zeichneBald();
};
// Ein eigener Fehler: zuerst die Eingabe beiseite, dann „Heute“. Klappt auch das nicht, sagt sie es der Hülle, und die zeigt die Notseite (Vertrag 7)
const rette = (ort, e) => {
  meldeFehler(ort, fehlerart(e));
  if (RETTET || !BEREIT) return schreibe("gezeichnet", { laufend: Math.max(1, LAUFEND), ok: false, zeichen: 0 });
  RETTET = true;
  try {
    const offen = S.blatt || S.frage;
    WARTE = SENDET = GESCHEITERT = null;
    S = start(STAND.zustand === "einrichtung" ? { blatt: "einrichten", schritt: STAND.einrichtung.schritt, insulin: STAND.einrichtung.insulin } : {});
    if (offen) schicke({ name: "sicherung_verwerfen", inhalt: { folge: FOLGE, warum: "zeichnen" } });
    zeichne();
  } catch (x) {
    meldeFehler("retten", fehlerart(x));
    schreibe("gezeichnet", { laufend: Math.max(1, LAUFEND), ok: false, zeichen: 0 });
  }
};
window.addEventListener("error", e => rette("Seite", e.error));
window.addEventListener("unhandledrejection", e => rette("Seite", e.reason));
const meldeGezeichnet = () => {};      // das Lebenszeichen geht nach jedem Stand hinaus, nicht nach jedem Bild (empfange)

const beginne = () => {
  S = start();
  W = { eintraege: [], notizen: [], umstaende: [], fav: [], werte: {}, offen: null };
  SENDET = { lange: false };
  kleide();
  lade();
  takt();
};
