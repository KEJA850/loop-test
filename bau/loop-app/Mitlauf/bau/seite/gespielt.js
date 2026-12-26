"use strict";
/* Nur am PC: alles, was in der Vorlage gespielt ist. In der App tritt vor.js und nach.js an diese Stelle, mit denselben Namen (umwelt.md).
   Diese Datei steht in der Seite vor regeln.js. Darum wird hier nur festgelegt und nichts ausgeführt, was die Regeln schon braucht. Los geht es mit LOS(), ganz am Ende von regeln.js. */

// ---------- Uhr und Tag ----------
// Gespielt: Es ist der 23.12.2026, 12:41 Uhr, das iPhone steht 60 Minuten vor der Weltzeit. Der Nullpunkt liegt am PC auf 0 Uhr dieses Tages, dann lassen sich Zeiten im Kopf rechnen
let JETZT = 12 * 60 + 41, NULLPUNKT, ZONEN;
const stelleAbstand = abstand => { NULLPUNKT = Date.UTC(2026, 11, 23) / 60000 - abstand; ZONEN = [{ zone: "gespielt", abstaende: [{ ab: -Infinity, abstand }] }]; };      // 120 ist Sommerzeit. Mit ABSTAND=120 davor laufen alle Prüfungen ein zweites Mal
stelleAbstand(+(location.hash.match(/abstand=(-?[0-9]+)/)?.[1] ?? 60));
let TESTBEGINN = -4 * 1440;
let GENAU = () => JETZT;      // die Uhr mit Sekunden
const LERNTBIS = () => 1440 + 9 * 60 + 10;      // bis dahin vergleicht Loop nicht. In der App: Testbeginn plus 24 Stunden

// ---------- Ausgangslage ----------
const anfang = () => [
  { id: 1, zeit: 642, typ: "Mahlzeit", g: 45, du: 4, loop: 3.4, note: null },
  { id: 2, zeit: 560, typ: "Nur Essen", g: 15, hypo: true },
  { id: 3, zeit: 440, typ: "Mahlzeit", g: 38, du: 3.5, loop: 4.1, note: "zu viel" },
  { id: 4, zeit: 1265 - 1440, typ: "Korrektur", du: 1, loop: 0.6, note: "passend" },
  { id: 5, zeit: 1120 - 1440, typ: "Mahlzeit", g: 62, du: 6, loop: null, grund: "verz", verz: true, spaeter: 3, std: 2 },
  { id: 7, zeit: 960 - 1440, typ: "Pumpe", art: "Weniger", rate: .4, text: "0,40 IE/h", bis: 960 - 1440 + 90 },
  { id: 6, zeit: 735 - 1440, typ: "Mahlzeit", g: 50, du: 4.5, loop: 4.5, note: "passend" }].map(e => ({ eingabe: e.zeit, ...e }));
// Neue Nummern beginnen über jeder, die es in dieser Welt schon gibt. Sonst bekäme ein neuer Umstand die Nummer eines alten, und beim Löschen verschwänden zwei Notizen auf einmal
const welt = m => {
  const w = ausgangslage(m);
  nr = Math.max(nr, ...[w.eintraege, w.geloescht, w.notizen, w.umstaende, w.fav].flat().map(x => x.id));
  return w;
};
const ausgangslage = m => ({ eintraege: anfang(), besonders: {}, sensor: true, insulin: "NovoRapid", lage: "normal", geteilt: m?.lage === "leer" ? null : 1110 - 2880, gesendet: {}, ende: 0, werteAlt: {}, insulinAlt: [], uhrAlt: [], geloescht: [], pumpenuhr: { gleich: m?.lage === "leer" && m.werte ? null : true, seit: null, abstand: abstandUm(JETZT) - (m?.lage === "sommer" ? 60 : 0) }, notizen: [], umstaende: [], artenWeg: [], fav: [{ id: 1, n: "Müsli", g: 45, t: "normal" }, { id: 2, n: "Pizza", g: 80, t: "langsam" }], werte: Object.fromEntries(Object.entries(WDEF).map(([k, d]) => [k, d.stand.map(x => [...x])])), ...m });

// ---------- Lagen ----------
// Die Auswahl „Situation ausprobieren“ setzt W.lage. Die Regeln kennen nur die Namen aus dem Vertrag (bau/bruecke.md, 4.1), und davon können mehrere zugleich gelten (W.dazu)
const VERTRAGSNAMEN = { bluetooth: ["bluetooth_aus"], gesperrt: ["bluetooth_verboten"], uhr: ["uhr_falsch"], luecke: ["aenderung_fehlt"], sommer: ["uhr_neu"], ablauf: ["laeuft_bald_ab"], vergessen: ["zucker_steigt"], stumm: ["mitteilungen_aus"], leer: ["lernt"] };
const IST = l => (VERTRAGSNAMEN[W.lage] || [W.lage]).includes(l) || !!W.dazu?.includes(l);
// Der wichtigste zuerst, Tabelle in T23
const RANG = ["bluetooth_aus", "bluetooth_verboten", "uhr_falsch", "aenderung_fehlt", "uhr_neu", "laeuft_bald_ab", "zucker_steigt", "senden", "update", "mitteilungen_aus"];
const HINWEIS = () => RANG.find(l => IST(l)
  && !(l === "zucker_steigt" && W.eintraege.some(e => e.id > 10 && (e.g || e.du)))
  && !(l === "senden" && W.geteilt != null && tagNr(W.geteilt) === tagNr(JETZT))) ?? null;
const ERLEDIGT = l => {
  if ((VERTRAGSNAMEN[W.lage] || [W.lage]).includes(l)) W.lage = l === "zucker_steigt" ? "steigt" : "normal";
  if (W.dazu) W.dazu = W.dazu.filter(x => x !== l);
};
const ANGABE = () => ({ fassung: "Testfassung 1", ablauf: Date.UTC(2027, 2, 23) / 864e5, tage: W.lage === "leer" ? 1 : 5, zuckerwerte: W.lage === "leer" ? 36 : 1390 });

// ---------- Sensor ----------
const VERLAUF = [133,130,128,126,132,146,162,177,186,182,173,157,133,108,88,74,68,72,86,101,110,113,115,119,124,137,151,160,159,151,142,135,130,122,121,122];
const lageAlt = () => ["alt", "bluetooth", "gesperrt", "waermt"].includes(W.lage);
// Letzte Werte je Lage, alle 10 Minuten einer. Der Pfeil passt zum Schritt davor: ab 10 ↗ ↘, ab 20 ↑ ↓, ab 30 ⇈ ⇊ (G7BackfillMessage.swift:65-78, 1, 2 und 3 mg/dL je Minute)
const REIHE = { tief: [119, 101, 83, 67, 52, 40], hoch: [184, 216, 250, 285, 317, 346, 371, 391, 400], steigt3: [126, 130, 140, 158, 186, 220], steigt2: [126, 124, 128, 138, 152, 174], steigt: [133, 146, 162, 178, 193, 205], sinkt1: [150, 147, 142, 134, 123, 110], sinkt: [140, 134, 122, 103, 80], sinkt3: [160, 168, 170, 160, 138, 104], niedrig: [130, 117, 104, 90, 76, 62] }; REIHE.vergessen = REIHE.steigt;
const RICHTUNG = { "⇈": "steigt sehr schnell", "↑": "steigt schnell", "↗": "steigt", "→": "stabil", "↘": "sinkt", "↓": "sinkt schnell", "⇊": "sinkt sehr schnell" };
const PFEIL = { steigt3: "⇈", steigt2: "↑", steigt: "↗", vergessen: "↗", sinkt1: "↘", niedrig: "↘", sinkt: "↓", sinkt3: "⇊", ohnepfeil: "" };
const werteReihe = () => lageAlt() ? VERLAUF.slice(0, -2) : (r => r ? [...VERLAUF.slice(0, -r.length), ...r] : VERLAUF)(REIHE[W.lage]);
// W.kurve, W.zucker und W.wirkt setzen nur die Prüfungen: Werte, wie sie der Kern schickt
const KURVE = () => W.kurve || werteReihe().map((v, i) => [JETZT - 350 + i * 10, v]);
const ZUCKER = () => {
  if (W.zucker) return W.zucker;
  const zeit = JETZT - 2, letzter = { wert: 122, zeit: JETZT - 23 }, pfeil = PFEIL[W.lage] ?? "→";
  if (!W.sensor || W.suche && W.lage !== "waermt") return { zustand: W.suche ? "suche" : "kein_sensor" };
  if (W.lage === "waermt") return { zustand: "waermt", erster: 13 * 60 + 5, letzter };
  if (lageAlt()) return { zustand: "alt", letzter };
  if (W.lage === "tief" || W.lage === "hoch") return { zustand: W.lage, zeit };
  return { zustand: "wert", wert: werteReihe().at(-1), pfeil, wort: RICHTUNG[pfeil] || "", zeit };
};

// ---------- Loop rechnet ----------
// Gespielt: Loop rechnet. RECHENZEIT in Millisekunden, 0 heißt sofort, null heißt „erst mit loopFertig()“, damit die Prüfungen das Warten steuern können
let RECHENZEIT = 900, WARTET = [];
const loopFertig = statt => { const l = WARTET; WARTET = []; for (const [id, zahl] of l) { const e = eintrag(id); if (!e || !rechnet(e)) continue; fertigGerechnet(e, statt || zahl); if (["vergleich", "eintrag"].includes(S.blatt) && S.id === id) { zeichneBald(); if (S.blatt === "vergleich") deckeAuf(); } else if (!S.blatt) zeichneBald(); } };      // geändert oder gelöscht, während er rechnete: Die Zahl gilt für etwas anderes und fällt weg
const RECHNE = (id, s) => { const l = loopWert(s), zahl = { loop: Math.min(l, maxBolus()), gekappt: l >= maxBolus() }; if (!l) zahl.null0 = { null2: "bereich", null3: "unter_bereich", null4: "klein" }[W.lage] || "tief"; WARTET.push([id, zahl]); if (W.lage === "rechnet") return; if (RECHENZEIT === 0) { const e = eintrag(id); WARTET.pop(); fertigGerechnet(e, zahl); } else if (RECHENZEIT) { const w = W; setTimeout(() => { if (W === w) loopFertig(); }, RECHENZEIT); } };
const loopWert = s => W.lage.startsWith("null") || faellt() || zuTief(s) ? 0 : Math.max(0, Math.round((s.art === "Mahlzeit" ? lies(s.kh) / 13.2 : 0.8) * 20) / 20);
const neuSeit = k => W.eintraege.filter(e => e.id > 10 && abs(e) > JETZT - 240).reduce((s, e) => s + (e[k] || 0), 0);
// Solange Loop für einen Eintrag rechnet, fehlt die neue Dosis noch in der Summe. Dann steht da keine Zahl
const WIRKT = () => {
  if (W.wirkt) return W.wirkt;
  if (W.lage === "abgleich" || W.eintraege.some(rechnet)) return null;
  const leer = W.lage === "leer", insulin = (leer ? 0 : 2.1) + neuSeit("du"), essen = (leer ? 0 : 18) + neuSeit("g"), kurve = f => Array.from({ length: 25 }, (_, i) => f(i / 4));
  return { insulin, essen, insulin_kurve: kurve(h => insulin * Math.max(0, 1 - h / 6) ** 2), essen_kurve: kurve(h => essen * Math.max(0, 1 - h / 3)) };
};

// ---------- Dateien ----------
// Die Datendatei für Kevin: ganzer Test, Format 1, beschrieben in loop-auswertung/DATENFORMAT.md
const zuckerZeit = e => { const m = Math.floor(((e.berechnet ?? e.eingabe ?? abs(e)) - JETZT + 350) / 10); return e.finger || m < 0 ? null : iso(JETZT - 350 + Math.min(m, werteReihe().length - 1) * 10); };      // Messzeit des letzten Sensorwerts, den Loop kannte
const eintragDatei = e => ({ id: String(e.id), art: { Mahlzeit: "mahlzeit", Korrektur: "korrektur", "Nur Essen": "nur_essen" }[e.typ], zeit: iso(abs(e)), eingabe: iso(e.eingabe ?? abs(e)),
  gramm: e.g ?? null, essen_zeit: e.g ? iso(abs(e) + (e.essvor || 0)) : null, tempo: e.g ? e.tempo || "normal" : null, gegen_unterzucker: !!e.hypo, dosis: e.du ?? null, womit: e.du ? (e.pen ? "pen" : "pumpe") : null,
  verzoegert: e.verz ? { spaeter: e.spaeter, dauer_h: e.std, abgebrochen: e.abbruch ? iso(abs(e) + e.std * 60) : null, geplant: e.geplant ? { dosis: e.geplant[0], spaeter: e.geplant[1], dauer_h: e.geplant[2] } : null } : null,
  loop: e.loop == null ? null : { ie: e.loop, ie_genau: e.loop, begrenzt: !!e.gekappt, null_grund: e.loop ? null : e.null0 || "tief", berechnet: iso(e.berechnet ?? e.eingabe ?? abs(e)), zucker: null, zucker_zeit: zuckerZeit(e), insulin_aktiv: null, essen_aktiv: null, fingertest: (f => f ? [iso(abs(f)), f.wert] : null)(e.finger && [...W.eintraege, ...W.geloescht].find(x => x.id === e.finger)) },
  ohne_vergleich: e.du && e.loop == null ? rechnet(e) ? "unklar" : e.grund : null, bewertungen: e.bewertungen || (e.note ? [{ zeit: iso(abs(e)), note: e.note }] : []), frueher: e.frueher || [], geloescht: e.geloescht == null ? null : iso(e.geloescht) });
// Was vor einer Änderung dastand. In der App schreibt das der Kern
const MERKALT = e => { const { frueher, ...stand } = eintragDatei(e); (e.frueher ||= []).push({ bis: iso(JETZT), stand }); };
// Aus „alter Wert galt bis“ wird „neuer Wert gilt ab“
const staende = (alt, jetzt) => { let ab = TESTBEGINN, eingabe = TESTBEGINN; return [...(alt || []), { wert: jetzt }].map(a => { const x = { wert: a.wert, ab: iso(ab), eingabe: iso(eingabe) }; ab = a.bis; eingabe = a.eingabe; return x; }); };
// Loops Durchgänge, hier erfunden, aber passend zur erfundenen Kurve und zu den Einträgen: einer je Zuckerwert, immer zehn Stellen. In der App kommen sie fertig aus Loop, zu sehen sind sie nirgends
const gerechnet = () => !W.sensor || werteFehlen().length ? [] : werteReihe().map((v, i, w) => {
  const t = JETZT - 350 + i * 10, wirkt = (k, h) => W.eintraege.reduce((s, e) => s + (e[k] && abs(e) <= t ? e[k] * Math.max(0, 1 - (t - abs(e)) / 60 / h) : 0), 0), ie = wirkt("du", 6), g = wirkt("g", 3), r = (x, n) => Math.round(x * 10 ** n) / 10 ** n;
  const ende = r(Math.max(20, v + 1.5 * (i ? v - w[i - 1] : 0) + 4.5 * g - 45 * ie), 1), tief = Math.min(v, ende), [unten, oben] = paare(galt(W.werteAlt["Korrekturbereich"], W.werte["Korrekturbereich"], t)).reverse().find(q => q[0][0] <= pumpenMin(t)).map(q => lies(q[1]));
  const rate = tief < wertUm("Sicherheitsgrenze", t) ? 0 : ende >= unten && ende <= oben ? null : r(Math.max(0, Math.min(wertUm("Maximale Basalrate", t), basalUm(t) + 2 * (ende - (unten + oben) / 2) / wertUm("Korrekturfaktor", t))), 4);
  return [iso(t), iso(t), null, rate, rate == null ? null : 30, ende, tief, r(ie, 3), r(g, 1), Math.min(i + 1, 13)]; });
function datenDatei() {
  const alle = [...W.eintraege, ...W.geloescht].sort((a, b) => abs(a) - abs(b) || a.id - b.id), zeilen = (n, zl) => { const f = lies; return istBereich(n) ? paare(zl).map(([a, b]) => [uhrzeit(a[0]), f(a[1]), f(b[1])]) : zl.map(x => [uhrzeit(x[0]), f(x[1])]); };
  const w = W.sensor ? werteReihe() : [];
  return { format: 1, app: { fassung: "Testfassung 1", loop_version: "3.14.15", bau: "Vorlage", iphone: "Vorlage", ios: "" }, einheit: "mg/dL", erstellt: iso(JETZT), test_beginn: iso(TESTBEGINN),
    zucker: [...w.map((v, i) => [iso(JETZT - 350 + i * 10), v, v <= 40 ? "tief" : v >= 400 ? "hoch" : "s"]), ...fingerTests().map(e => [iso(abs(e)), e.wert, "f"])],
    eintraege: alle.filter(e => e.typ !== "Pumpe" && e.typ !== "Zucker").map(eintragDatei),
    pumpe: alle.filter(e => e.typ === "Pumpe").map(e => { const bis = e.geloescht == null ? ende(e) : e.bis ?? Infinity, l = pumpen(), n = e.geloescht == null && l[l.indexOf(e) - 1], endeUm = e.endeEingabe ?? (n && abs(n) === bis && e.bis !== bis ? n.eingabe : null); return { id: String(e.id), art: e.art.toLowerCase(), beginn: iso(abs(e)), ende: bis === Infinity ? null : iso(bis), ende_eingabe: endeUm == null ? null : iso(endeUm), geplant: e.art === "Pausiert" ? null : iso(e.geplant ?? e.bis), rate: e.rate ?? null, prozent: e.prozent ?? null, eingabe: iso(e.eingabe ?? abs(e)), geloescht: e.geloescht == null ? null : iso(e.geloescht) }; }),
    werte: Object.keys(W.werte).flatMap(n => staende(W.werteAlt[n], W.werte[n]).map(({ wert, ...x }) => ({ name: n, ...x, zeilen: zeilen(n, wert) }))),
    insulin: staende(W.insulinAlt, W.insulin).map(({ wert, ...x }) => ({ name: wert, ...x })),
    pumpenuhr: staende(W.uhrAlt, W.pumpenuhr.abstand).map(({ wert, ...x }) => ({ abstand: wert, ...x })),
    durchgaenge: gerechnet(), umstaende: [...W.umstaende].sort((a, b) => a.beginn - b.beginn || a.id - b.id).map(u => ({ id: String(u.id), art: u.art, beginn: iso(u.beginn), ende: u.ende == null ? null : iso(u.ende), eingabe: iso(u.eingabe), geloescht: u.geloescht == null ? null : iso(u.geloescht) })),
    tage: Object.entries(W.besonders).filter(([, an]) => an).map(([tag]) => tag).sort().map(datum => ({ datum, besonders: true })) };
}
// Die eigene Datei für Kevin: reiner Text, ohne Programm lesbar, Neues zuerst
const notizDatei = () => {
  const block = l => [...l].sort((a, b) => abs(b) - abs(a)).map(n => `${datumVoll(tagNr(abs(n)))}, ${uhr(abs(n))} Uhr, Seite „${n.seite}“, Zucker: ${n.zucker}${umstandVon(n) ? `, Art: ${ARTEN[umstandVon(n).art]}` : ""}\n${n.text}\n`).join("\n"), alle = W.notizen.filter(n => n.text), neu = alle.filter(n => n.neu), alt = alle.filter(n => !n.neu);      // eine Art ohne Text steht nur in der Datendatei
  return `Notizen zur Testfassung 1\nErstellt: ${datumVoll(tagNr(JETZT))}, ${uhr(JETZT)} Uhr\nAnzahl: ${alle.length}\n` + (neu.length ? `\nNEU SEIT DEM LETZTEN SENDEN\n\n${block(neu)}` : "") + (alt.length ? `\nSCHON GESENDET\n\n${block(alt)}` : "") + (alle.length ? "" : "\nKeine Notizen.\n") + `\nTECHNIK\n\nApp gestartet: 23.12.2026, 07:02 Uhr, geöffnet\nApp gestartet: 22.12.2026, 21:58 Uhr, im Hintergrund vom Sensor\n` + W.eintraege.filter(e => e.grund === "unklar").map(e => `${iso(abs(e)).slice(0, 16).replace("T", " ")}, Eintrag ${e.id}: Loop konnte nicht rechnen (Fehlerart steht in der echten App hier)\n`).join("");
};
// Was in der letzten Datei stand. Kommt danach etwas dazu, muss sie nochmal senden. Sensorwerte und Loops Durchgänge zählen nicht, die kommen alle 5 Minuten
const endeStand = () => { const { erstellt, zucker, app, durchgaenge, ...d } = datenDatei(); return JSON.stringify([d, zucker.filter(z => z[2] === "f"), W.notizen.map(n => n.text)], (k, v) => k === "zucker_zeit" ? undefined : v); };
const NEUSEITDEM = () => {
  if (W.geteilt == null) return { alles: true };
  const eintraege = W.eintraege.filter(e => W.gesendet[e.id] !== JSON.stringify(e)).length, notizen = W.notizen.filter(n => n.neu).length;
  return { alles: false, eintraege, notizen, sonst: !eintraege && !notizen && !!W.standGesendet && W.standGesendet !== endeStand() };
};
const TESTENDE = () => W.ende;      // wie weit „Test beenden“ ist

// ---------- Was sonst das iPhone macht ----------
let A = { design: "klar", modus: "auto", bild: null, aussen: true };
const STATUS = () => `<div class="status"><span>${uhr(JETZT)}</span><span>5G</span></div>`;
const STRICH = () => `<button class="strich" data-tu="raus" aria-label="App verlassen, zum Startbildschirm"></button>`;
const IPHONE = () => sagen("Auf dem iPhone öffnen sich hier die Einstellungen von Loop Test.");
const BILDWAHL = () => document.getElementById("galerie").click();
const SUCHEN = () => {
  const erst = S.erst, w = W;
  setTimeout(() => {
    if (W !== w || !W.suche) return;
    const da = W.lage !== "nichtda" && !lageAlt();
    W.suche = false;
    W.vergeblich = !da && !W.sensor;
    if (da) W.sensor = true;
    gesucht(da, erst);
    zeichneBald();
  }, 1500);
};
const VORBEREITEN = () => {
  const s = S;
  setTimeout(() => {
    if (S !== s || s.blatt !== "laden") return;
    s.blatt = W.lage === "export" ? "kaputt" : "teilen";
    if (W.lage === "export") W.lage = "normal";
    zeichneBald();
  }, 1100);
};
const TEILMENUE = () => [
  `Loop-Test${W.lage === "unlesbar" ? "" : W.lage === "leer" ? ", 1 Tag" : ", 5 Tage"}`,
  W.lage === "unlesbar" ? "4 Dateien" : "2 Dateien, 2,4 MB: Daten und Notizen",
  `<div class="ziele">${[["AirDrop", "luft"], ["Nachrichten", "blase"], ["Dateien", "ordner"]].map(([t, i]) => `<button data-tu="gesendet" data-w="${t}"><span>${icon(i, 30)}</span>${t}</button>`).join("")}</div>`
];
const minikurve = (h, farbe, band) => { const w = werteReihe().slice(lageAlt() ? -17 : -19), hi = Math.max(207, Math.max(...w) + 9), X = i => 4 + i / 18 * 326, Y = v => h - 4 - (v - 36) / (hi - 36) * (h - 8); return `<svg viewBox="0 0 338 ${h}" aria-hidden="true"><rect y="${Y(180)}" width="338" height="${Y(70) - Y(180)}" rx="4" fill="${band}"/><polyline points="${w.map((v, i) => X(i) + "," + Y(v)).join(" ")}" fill="none" stroke="${farbe}" stroke-width="3" stroke-linejoin="round" stroke-linecap="round"/>${lageAlt() ? "" : `<circle cx="${X(w.length - 1)}" cy="${Y(w.at(-1))}" r="5" fill="${farbe}"/>`}</svg>`; };
const MITTEILUNG = {
  alt: ["Keine Zuckerwerte seit 20 Minuten", "Bitte die App einmal öffnen. Schau in die Dexcom-App. Hat auch sie keinen Wert, miss am Finger. Kurz nach einem Sensorwechsel ist das normal. Deine Pumpe ist nicht betroffen."],
  bluetooth: ["Bluetooth ist aus", "Auch die Dexcom-App bekommt keine Werte und gibt keinen Alarm. Schalte es ein. Deine Pumpe ist nicht betroffen."],
  ablauf: ["App läuft am 23. März 2027 ab", "Bitte Daten senden und bei Kevin melden. Deine Pumpe ist nicht betroffen."],
  gesperrt: ["Loop Test darf Bluetooth nicht benutzen", "Darum kommen hier keine Zuckerwerte. Erlaube es in den iPhone-Einstellungen. Die Dexcom-App und deine Pumpe sind nicht betroffen."],
  uhr: ["Uhr am iPhone stimmt nicht", "Stell sie auf „Automatisch einstellen“. Deine Pumpe ist nicht betroffen."]
};
function aussen(s) {
  const an = A.aussen && W.offen?.blatt !== "einrichten" && W.offen?.zurueck !== "einrichten", q = { ...Z() }; q.a = q.a.replace(/vor (\d+) Min\./, (x, m) => "um " + uhr(JETZT - m)); const m = MITTEILUNG[W.lage] || (W.vergeblich && !W.suche && !W.sensor && MITTEILUNG.alt), sag = q.weg ? "unbekannt" : zahl(q) ? [q.g, q.wort].filter(Boolean).join(", ") : q.art === "tief" ? "unter dem Messbereich" : "über dem Messbereich", wann = `. ${q.a}`, einheit = zahl(q) ? ["mg/dL", q.wort].filter(Boolean).join(", ") : "";
  const insel = !an ? '<span class="insel"></span>' : s.insel ? `<button class="insel gross" data-tu="rein" aria-label="Zucker ${sag}${wann}${q.rat ? RAT : ""} App öffnen"><span class="zeile"><b>${wert()}</b><span class="grau">${einheit}</span></span>${W.sensor ? minikurve(62, "#fff", "#17402D") : ""}<span class="zeile grau"><span>${q.a}</span><span>Loop Test</span></span>${q.rat ? `<span class="grau">${RAT.trim()}</span>` : ""}</button>` : `<button class="insel an" data-tu="rein" aria-label="Zucker ${sag}. App öffnen"><span class="${q.weg ? "grau" : ""}">${wert()}</span>${q.weg ? "" : `<span class="grau messzeit">${uhr(JETZT - 2)}</span>`}</button>`;
  if (s.ansicht === "sperre") return `<div class="aussen"><span class="insel"></span><div class="uhrzeit"><span>${datum(tagNr(JETZT), { weekday: "long", day: "numeric", month: "long" })}</span><b>${uhr(JETZT)}</b></div>${m ? `<div class="mitteilung ${lageAlt() ? "tief" : ""}"><i>${icon("heute", 24)}</i><div><b>${m[0]}</b><br><span>${m[1]}</span></div><small>jetzt</small></div>` : ""}${an ? `<button class="sperrkarte" data-tu="rein" aria-label="Loop Test, gibt kein Insulin ab. Zucker ${sag}${wann}${q.rat ? RAT : ""} App öffnen"><span class="kopfzeile"><span>Loop Test</span><span>gibt kein Insulin ab</span></span><span class="zeile"><b>${wert()}</b><span class="leise">${einheit}</span></span>${W.sensor && !lageAlt() ? minikurve(74, "var(--text)", "var(--band)") : ""}<span class="leise">${q.a}${q.rat ? RAT : ""}</span></button>` : ""}<button class="sperrtaste" data-tu="rein">Entsperren</button></div>`;
  return `<div class="aussen">${STATUS()}${insel}<div class="symbole">${[["Nachrichten", "blase"], ["Fotos", "foto"], ["Dateien", "ordner"], ["Kontakte", "person"], ["Dexcom G7", "sensor"]].map(([t, i]) => `<span><i>${icon(i, 30)}</i>${t}</span>`).join("")}<button data-tu="rein"><i>${icon("heute", 32)}</i>Loop Test</button></div><div class="hilfe"><span>${an ? "Auch in anderen Apps steht der Zucker oben neben der Kamera. Nach etwa 8 Stunden blendet das iPhone ihn aus, bis du Loop Test wieder öffnest." : "Die Anzeige ist ausgeschaltet."}</span>${an ? `<button data-tu="insel">${s.insel ? "Wieder klein" : "Gedrückt halten"}</button>` : ""}<button data-tu="sperren">iPhone sperren</button></div></div>`;
}
const AUSSEN = s => s.ansicht === "home" || s.ansicht === "sperre" ? aussen(s) : "";
const verlassen = ansicht => { S.meldung = ""; if (S.frage || S.blatt && !["laden", "teilen", "kaputt", "verbinden"].includes(S.blatt) && !unberuehrt(S)) W.offen = S; S = start({ ansicht }); };
// Knöpfe, die es nur am PC gibt oder die dort mehr tun
const NUR_PC = {
  // Hat sich seit der letzten Datei etwas geändert, geht „Test beenden“ von vorne los
  testende: () => { if (W.ende && W.endeStand !== endeStand()) W.ende = 0; auf("testende"); },
  raus: () => verlassen("home"),
  sperren: () => verlassen("sperre"),
  rein: () => { S = W.offen || start(); W.offen = null; },
  insel: () => S.insel = !S.insel,
  gesendet: w => { S.blatt = S.ausEnde ? "testende" : null; if (S.ausEnde && w !== "Dateien") { W.ende = Math.max(W.ende, 1); W.endeStand = endeStand(); } if (w === "Dateien") sagen("Nur auf deinem iPhone gespeichert, Kevin hat sie noch nicht."); else { W.geteilt = JETZT; W.standGesendet = endeStand(); W.notizen.forEach(n => n.neu = false); W.gesendet = Object.fromEntries(W.eintraege.map(e => [e.id, JSON.stringify(e)])); sagen(`An ${w} übergeben.`); } }
};

// ---------- Der Kern, gespielt ----------
// Gespielt: Hier führt in der App die Brücke die Aktion aus. Am PC passiert sie gleich, außer eine Lage spielt den Kern
const KERN = {
  langsam: (tu, w) => { const warte = SENDET = { lange: false }, w0 = W; setTimeout(() => { if (SENDET === warte && W === w0) { warte.lange = true; zeichneBald(); } }, 1000); setTimeout(() => { if (SENDET !== warte) return; SENDET = null; if (W === w0) TU[tu](w); zeichneBald(); }, 3000); },
  doppelt: (tu, w) => { const davor = W.eintraege.length; TU[tu](w); schonDa(W.eintraege.length > davor ? W.eintraege[0].id : null); },
  abgelehnt: (tu, w) => abgelehnt(tu === "ja" && S.frage.tu === "dosis"),
  nacht: (tu, w) => { if (tu !== "ja" || S.frage.neu) TU[tu](w); else uhrGeht(1440 + 5); }
};
const FUEHRE = (tu, w) => {
  const fest = S.fest, davor = fest && new Map(gespeichert().map(x => [x, zeitenVon(x).join()]));
  if (KERN[W.lage] && !OHNE_PROBE.includes(tu) && vorschau(tu, w).bucht) KERN[W.lage](tu, w); else TU[tu](w);
  // Was gerade gespeichert wurde, nimmt seinen Abstand aus dem Blatt mit. In der App macht das der Kern, und vor.js trägt ihn wieder ein
  if (fest) gespeichert().filter(x => davor.get(x) !== zeitenVon(x).join()).flatMap(zeitenVon).forEach(t => { if (fest[t] != null) FEST.set(t, fest[t]); });
};
const gespeichert = () => [...W.eintraege, ...W.notizen, ...W.umstaende];
const zeitenVon = x => [x.zeit, x.bis, x.beginn, x.ende, x.zeit + (x.essvor || 0), x.zeit + Math.round((x.std || 0) * 60)].filter(Number.isFinite);

// ---------- Die Seite neben dem Telefon ----------
const GETIPPT = () => {};      // in der App: angefangene Eingabe sichern
const GEZEICHNET = () => {
  document.getElementById("notizdatei").textContent = notizDatei();
  if (document.getElementById("datendatei").closest("details").open) document.getElementById("datendatei").textContent = JSON.stringify(datenDatei(), null, 1);
};
document.querySelector(".datei").addEventListener("toggle", () => zeichne());
const e45 = { blatt: "eintragen", kh: "45", dosis: "4,0", feld: "dosis" };
// Dritter Eintrag: andere Ausgangslage für diesen Bildschirm
const SPRUNG = [
  ["Erster Start", { blatt: "einrichten" }, { werte: {}, eintraege: [], lage: "leer" }], ["Insulin wählen", { blatt: "einrichten", schritt: 2 }, { werte: {}, eintraege: [], lage: "leer" }], ["Werte eintragen", { blatt: "einrichten", schritt: 3, insulin: "NovoRapid" }, { werte: { Basalrate: [[0, "0,80"], [360, "0,95"]] }, eintraege: [], lage: "leer" }],
  ["Heute", {}], ["Eintragen", e45], ["Rückfrage", { ...e45, get frage() { return rueckfrage(start(e45)); } }], ["Vergleich", { blatt: "vergleich", id: 1, offen: true }], ["Kein Vergleich möglich", { blatt: "vergleich", id: 5, offen: true }],
  ["Essen genauer", { ...e45, blatt: "essen", tempo: "langsam", essvor: 20 }], ["Lieblingsessen anlegen", { blatt: "fav", favname: "Müsli mit Obst", favg: "52", favt: "normal", feld: "favg" }], ["Nur Essen", { blatt: "eintragen", tempo: "schnell", art: "Nur Essen", kh: "15", hypo: true }], ["Uhrzeit ändern", { blatt: "zeit", vor: 30, zeitVon: "eintragen", kh: "45", dosis: "4,0" }], ["Verzögerter Bolus", { blatt: "eintragen", kh: "62", dosis: "6,0", verz: true, spaeter: "3,0", std: "2", feld: "std" }], ["Pumpe umgestellt", { blatt: "eintragen", art: "Pumpe", pumpe: "Weniger", rate: "0,40", dauer: "1", feld: "rate" }],
  ["Fingertest", { blatt: "finger", finger: "115", feld: "finger" }, { lage: "alt" }], ["Zucker hoch", {}, { lage: "steigt" }], ["Notiz an Kevin", { blatt: "notiz", seite: "Heute", notiztext: "Die Kurve war heute früh kurz weg, danach war alles wieder normal." }], ["Notiz mit Art", { blatt: "notiz", seite: "Heute", notizart: "sport", vor: 160, get notizende() { return JETZT - 85; } }], ["Hilfe gebraucht", { blatt: "notiz", seite: "Heute", notizart: "schwer", vor: 60 }], ["Auswahl anpassen", { blatt: "arten", zurueck: "notiz", seite: "Heute" }, { artenWeg: ["periode"] }], ["Notizen in Daten", { ansicht: "daten" }, { umstaende: [{ id: 93, art: "sport", beginn: 1020 - 1440, ende: 1095 - 1440, eingabe: 1100 - 1440, geloescht: null }, { id: 95, art: "pod", beginn: 430, ende: null, eingabe: 432, geloescht: null }], notizen: [{ id: 92, text: "Laufen mit einer Freundin.", zeit: 1020 - 1440, seite: "Heute", zucker: "118, stabil", neu: true, umstand: 93 }, { id: 94, text: "", zeit: 430, seite: "Heute", zucker: "128, stabil", neu: true, umstand: 95 }, { id: 90, text: "Die Kurve war heute früh kurz weg, danach war alles wieder normal.", zeit: 445, seite: "Heute", zucker: "kein Wert", neu: true }, { id: 91, text: "Bei „Verzögert“ wusste ich nicht, was ich eintragen soll.", zeit: 1130 - 1440, seite: "Verlauf", zucker: "130, stabil", neu: false }] }], ["Wirkt noch", { blatt: "wirkt" }], ["Hinweis auf Heute", {}, { lage: "sommer" }], ["Eintrag ansehen", { blatt: "eintrag", id: 3 }], ["Verlauf", { ansicht: "verlauf" }], ["Daten senden", { ansicht: "daten" }], ["Test beenden", { blatt: "testende", ansicht: "daten" }, { ende: 1 }], ["Einstellungen", { ansicht: "einstellungen" }], ["Meldungen", { ansicht: "einstellungen", blatt: "meldungen" }], ["Damit nichts fehlt", { ansicht: "einstellungen", blatt: "tipps" }], ["Deine Werte", { ansicht: "einstellungen", blatt: "werteblatt" }], ["Wert ändern", { ansicht: "einstellungen", blatt: "wert", wert: "Basalrate", zurueck: "werteblatt", feld: "1", zeilen: [[0, "0,80"], [360, "0,95"]], seit: null }], ["Aussehen", { ansicht: "einstellungen", blatt: "aussehen" }], ["Andere App offen", { ansicht: "home" }], ["Anzeige oben, groß", { ansicht: "home", insel: true }], ["Sperrbildschirm", { ansicht: "sperre" }]];
const kopie = m => { const k = start(m); if (k.zeilen) k.zeilen = k.zeilen.map(x => [...x]); return k; };
const LAGE = document.getElementById("lage");
document.getElementById("sprung").innerHTML = SPRUNG.map(([t], i) => `<li><button data-i="${i}">${t}</button></li>`).join("");
document.getElementById("sprung").addEventListener("click", e => { const b = e.target.closest("button"); if (!b) return; const x = SPRUNG[+b.dataset.i]; W = welt({ lage: LAGE.value === "leer" ? "normal" : LAGE.value, ...structuredClone(x[2] || {}) }); lageAnwenden(); if (W.ende) W.endeStand = endeStand(); S = kopie(x[1]); zeichne(); });
const lageAnwenden = () => { if (W.lage === "keinsensor" || W.lage === "nichtda" || W.lage === "leer" && !Object.keys(W.werte).length) W.sensor = false; };
LAGE.addEventListener("change", () => { SENDET = null; if (JETZT === 1440 + 5) JETZT = 761; W = welt({ lage: LAGE.value, ...(LAGE.value === "leer" ? { eintraege: [], geteilt: null } : {}), ...(LAGE.value === "senden" ? { geteilt: 1110 - 4320 } : {}) }); lageAnwenden(); S = start(LAGE.value === "export" ? { ansicht: "daten" } : LAGE.value === "nichtda" ? { blatt: "verbinden" } : {}); zeichne(); });
function anziehen() {
  try { localStorage.setItem("mitlauf-aussehen", JSON.stringify(A)); } catch (e) {}
  kleide();
  const echt = W;
  document.getElementById("klein").innerHTML = SPRUNG.map(([t, s, w]) => { W = welt(structuredClone(w || {})); return `<figure><div class="${klasse()}" inert aria-hidden="true">${telefon(kopie(s))}</div><figcaption>${t}</figcaption></figure>`; }).join("");
  W = echt;
}
const zeigeBild = u => { A.bild = u; anziehen(); zeichne(); };
document.getElementById("galerie").addEventListener("change", async e => {
  const f = e.target.files[0]; e.target.value = ""; if (!f) return;
  try {
    const b = await createImageBitmap(f), k = Math.min(1, 1300 / Math.max(b.width, b.height)), c = document.createElement("canvas");
    c.width = Math.round(b.width * k); c.height = Math.round(b.height * k); c.getContext("2d").drawImage(b, 0, 0, c.width, c.height); zeigeBild(c.toDataURL("image/jpeg", .82));
  } catch (x) { sagen("Dieses Bild lässt sich hier nicht öffnen. Nimm ein JPG oder PNG."); zeichne(); }
});
const svg = t => "data:image/svg+xml," + encodeURIComponent(`<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 393 852" preserveAspectRatio="xMidYMid slice">${t}</svg>`);
const BEISPIELE = [
  svg('<linearGradient id="h" x2="0" y2="1"><stop stop-color="#5BA7D9"/><stop offset=".6" stop-color="#DCEFF5"/></linearGradient><rect width="393" height="852" fill="url(#h)"/><path d="M0 420L90 250l60 90 80-190 90 180 73-90v620H0z" fill="#7C93A8"/><path d="M230 150l-34 82 24-10 14 18 20-22 20 12zM90 250l-28 54 20-6 14 12 16-16z" fill="#fff"/><path d="M0 560L110 440l90 80 90-110 103 110v332H0z" fill="#3F7A5B"/><path d="M0 690q110-80 210-20t183-30v212H0z" fill="#2B5A41"/>'),
  svg('<linearGradient id="h" x2="0" y2="1"><stop stop-color="#2B2358"/><stop offset=".35" stop-color="#B04A7A"/><stop offset=".6" stop-color="#FFB36B"/></linearGradient><rect width="393" height="852" fill="url(#h)"/><circle cx="250" cy="500" r="54" fill="#FFE7B0"/><path d="M0 520h393v332H0z" fill="#3B3A78"/><path d="M200 535h100M178 562h140M210 590h84M190 622h120" stroke="#FFC98A" stroke-width="7" stroke-linecap="round"/><path d="M0 760q90-50 190-20t203-30v142H0z" fill="#17173A"/>'), null];
[...document.getElementById("beispiele").children].forEach((b, i) => { b.style.backgroundImage = BEISPIELE[i] ? `url("${BEISPIELE[i]}")` : ""; if (!BEISPIELE[i]) b.style.cssText = "background:#C9D2D7;color:#14212B;text-shadow:none"; b.addEventListener("click", () => zeigeBild(BEISPIELE[i])); });
const ANZIEHEN = anziehen;
const LOS = () => {
  Object.assign(TU, NUR_PC);
  try { const g = JSON.parse(localStorage.getItem("mitlauf-aussehen")); if (g && DESIGNS[g.design] && ["auto", "hell", "dunkel"].includes(g.modus)) A = { design: g.design, modus: g.modus, aussen: g.aussen !== false, bild: /^data:image\//.test(g.bild || "") ? g.bild : null }; } catch (e) {}
  W = welt();
  S = start();
  anziehen();
  zeichne();
};
