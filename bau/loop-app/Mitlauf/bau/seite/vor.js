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
