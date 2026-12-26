// Hält blattfelder.json gegen die echten Regeln der Seite: Zweimal dieselben zufälligen Tipps, einmal ohne Unterbrechung,
// einmal wird nach JEDEM Tipp alles gesichert, weggeworfen und aus der Sicherung wieder aufgebaut. Der Bildschirm muss jedes Mal gleich sein.
// Aufruf: node blatt_probe.mjs [von] [bis] [Datei für ein paar der Sicherungen]
// bau/seite wird nur gelesen. Gezeichnet wird nichts, verglichen wird der Text, aus dem der Bildschirm entsteht.
import fs from "node:fs";
import vm from "node:vm";

const seite = name => fs.readFileSync(new URL(`../seite/${name}`, import.meta.url), "utf8");
const TABELLE = JSON.parse(fs.readFileSync(new URL("blattfelder.json", import.meta.url), "utf8"));
const KOMMT_VON = TABELLE.rueckfrage_kommt_von;
const NIE = Object.keys(TABELLE.blaetter_die_nicht_wiederkommen);

// Ein Dokument, das alles schluckt
const knoten = () => new Proxy(function () {}, {
  get: (t, k) => k === Symbol.toPrimitive ? () => "" : k === Symbol.iterator ? function* () {} : k === "open" ? false : k === "value" ? "normal" : k === "dataset" ? (t.d ||= {}) : k === "children" ? [] : k === "length" ? 0
    : ["scrollTop", "offsetTop", "offsetHeight", "clientHeight", "scrollHeight", "offsetWidth"].includes(k) ? 0 : t[k] ?? knoten(),
  set: (t, k, v) => { t[k] = v; return true; },
  apply: () => knoten(),
  construct: () => knoten()
});
// LOS() ganz am Ende würde zeichnen, dafür gibt es hier kein Dokument
const regeln = seite("regeln.js").replace(/\nLOS\(\);\s*$/, "\n");
const programm = new vm.Script(seite("gespielt.js") + "\n" + regeln + `
;W = welt();
S = start();
globalThis.V = { TU, start, telefon, blatt, frage, unberuehrt, vorschau, uhrGeht, abstandUm, merkUm, genau, festesFeld, nochmalAnders, eintrag, FUEHRE, zoneNeu, jedeZeit, FEST, gespeichert, zeitenVon,
  get S() { return S; }, set S(x) { S = x; }, get W() { return W; }, get JETZT() { return JETZT; }, get NULLPUNKT() { return NULLPUNKT; }, set GENAU(f) { GENAU = f; }, set RECHENZEIT(x) { RECHENZEIT = x; } };`);

function lade() {
  const doc = { getElementById: knoten, querySelector: knoten, querySelectorAll: () => [], documentElement: knoten(), body: knoten(), activeElement: null, createElement: knoten, addEventListener() {} };
  const c = vm.createContext({ document: doc, window: knoten(), location: { hash: "" }, localStorage: { getItem: () => null, setItem() {} }, matchMedia: () => ({ matches: false, addEventListener() {} }), getComputedStyle: knoten,
    setTimeout: () => 0, clearTimeout() {}, performance: { now: () => 0 }, structuredClone, console, ResizeObserver: class { observe() {} }, encodeURIComponent });
  programm.runInContext(c);
  const V = c.V;
  V.GENAU = () => V.JETZT + 33.4 / 60;
  V.RECHENZEIT = 0;
  V.S = V.start();
  return V;
}

// ---------- Hin und zurück, genau nach der Tabelle

const ID = n => `${n.toString(16).toUpperCase().padStart(8, "0")}-7A52-4C0B-9A57-0D1E5B7C2A11`;
const nummer = id => parseInt(id.slice(0, 8), 16);
const zwei = n => String(n).padStart(2, "0");
const text = (V, t) => {      // Minuten seit NULLPUNKT, auch mit Bruchteil -> Zeitpunkt
  const ab = V.abstandUm(Math.floor(t + 1e-6)), d = new Date(Math.round((V.NULLPUNKT + t + ab) * 60000));
  return d.toISOString().slice(0, 23) + (ab < 0 ? "-" : "+") + zwei(Math.floor(Math.abs(ab) / 60)) + ":" + zwei(Math.abs(ab) % 60);
};
const zeit = (V, s) => Date.parse(s) / 60000 - V.NULLPUNKT;
const abstandAus = s => (s[23] === "-" ? -1 : 1) * (+s.slice(24, 26) * 60 + +s.slice(27, 29));
const teilBlatt = S => S.blatt === "zeit" ? S.zeitVon : S.blatt;
const zeitplatz = S => { const b = teilBlatt(S); return ["eintragen", "essen", "fav", "favliste"].includes(b) ? S.art === "Pumpe" ? "pumpe_zeit" : "zeit" : b === "finger" ? "gemessen" : ["notiz", "arten"].includes(b) ? "notiz_beginn" : null; };

function sichere(V) {
  const S = V.S, J = V.JETZT, Z = {}, F = {}, fest = V.festesFeld(S);
  // Steht sie noch nicht fest, heißt es null. Sonst der Zeitpunkt, mit den Sekunden des Teils, zu dem sie gehört
  const vor = (v, feld = "vor", um = null) => typeof v !== "number" || !fest(feld, v) ? null : text(V, um != null && Math.floor(um) === J - v ? um : J - v);
  if (!S.frage && (!S.blatt || NIE.includes(S.blatt) || V.unberuehrt(S))) return null;
  const platz = zeitplatz(S), offen = S.blatt === "zeit";
  const um = platz === "pumpe_zeit" ? S.umPumpe : S.um;
  if (platz) Z[platz] = offen ? vor(S.vorAlt, "vorAlt", um) : vor(S.vor, "vor", um);
  if (platz !== "pumpe_zeit" && S.vorPumpe != null) Z.pumpe_zeit = vor(S.vorPumpe, "vorPumpe", S.umPumpe);
  if (offen && S.ziel === "andere") Object.assign(F, { pumpe_abstand: V.abstandUm(J) - S.vor, pumpe_abstand_beim_oeffnen: V.abstandUm(J) - S.vorStart });
  else if (offen) { Z.im_zeitblatt = vor(S.vor, "vor", um); if (S.vorStart != null) Z.beim_oeffnen = vor(S.vorStart, "vorStart"); }
  if (offen && S.ziel === "andereseit") F.pumpe_abstand = V.abstandUm(J) - S.uhrVor;
  if (S.mahl) { Z.dosis_zeit = vor(S.mahl.vor, "mahl.vor", S.um); Z.essen_zeit_vorher = vor(S.mahl.nur, "mahl.nur"); F.dosis_essen_abstand = S.mahl.essvor; }
  if (S.davor) { Z.zeit_unter_pumpe = vor(S.davor.vor, "davor.vor", S.um); F.art_unter_pumpe = S.davor.art; }
  if (S.abVor != null) Z.abgebrochen = vor(S.abVor, "abVor");
  if (S.standAb) Z.beim_oeffnen = text(V, +S.standAb.split("|")[1]);
  if (S.wert) Z.gilt_seit = S.seit == null ? null : vor(S.seit, "seit");
  if (["notiz", "arten"].includes(teilBlatt(S))) Z.notiz_ende = S.notizende == null ? null : text(V, S.notizende);
  const gleich = { kh: "kh", dosis: "dosis", spaeter: "spaeter", std: "std", verz: "verz", rate: "rate", dauer: "dauer", prozent: "prozent", umstellung: "pumpe", hypo: "hypo", tempo: "tempo", essen_abstand: "essvor", art: "art", feld: "feld", frisch: "frisch", finger: "finger",
    notiztext: "notiztext", notizart: "notizart", favname: "favname", favg: "favg", menge: "menge", seite: "seite" };
  for (const [f, s] of Object.entries(gleich)) if (S[s] !== undefined) F[f] = S[s];
  F.tempo_von_selbst = !!S.tempoAuto; F.hypo_war = S.hypoWar || null;
  if (S.feldAlt) F.feld_vorher = S.feldAlt;
  if (S.essAlt) F.essen_vorher = { tempo: S.essAlt[0], essen_abstand: S.essAlt[1], tempo_von_selbst: !!S.essAlt[2] };
  if (S.favt) F.favtempo = S.favt;
  if (S.favid !== undefined) F.favid = S.favid == null ? null : ID(S.favid);
  if (S.zeilen) F.zeilen = S.zeilen.map(([m, w]) => [zwei(Math.floor(m / 60)) + ":" + zwei(m % 60), w]);
  if (S.insulinNeu !== undefined) F.insulin_neu = S.insulinNeu;
  if (offen) { F.zeit_ziel = S.ziel; if (S.zeitVon) F.darunter = S.zeitVon; }
  if (S.danach) F.danach = { blatt: S.danach.blatt, id: ID(S.danach.id) };
  const eintrag = id => ({ art: { Pumpe: "pumpe", Zucker: "fingertest" }[V.eintrag(id)?.typ] || "eintrag", id: ID(id), beim_oeffnen: V.eintrag(id)?.typ === "Pumpe" || V.eintrag(id)?.typ === "Zucker" ? null : { alte_staende: V.eintrag(id)?.frueher?.length || 0 } });
  const n = S.notizid != null && V.W.notizen.find(n => n.id === S.notizid), u = n && V.W.umstaende.find(u => u.id === n.umstand);
  const bezug = S.aendern ? eintrag(S.aendern) : S.wert ? { art: "wert", name: S.wert, beim_oeffnen: { staende: (V.W.werteAlt[S.wert]?.length || 0) + 1 } }
    : n ? { art: "notiz", id: ID(n.id), beim_oeffnen: { text: n.text, art: u?.art ?? null, beginn: text(V, n.zeit), ende: u?.ende == null ? null : text(V, u.ende) } }
    : ["uhr", "andere", "andereseit"].includes(offen && S.ziel) || S.blatt === "pumpenuhr" ? { art: "pumpenuhr", beim_oeffnen: { staende: V.W.uhrAlt.length + 1 } }
    : S.blatt === "insulinblatt" || offen && S.ziel === "insulin" ? { art: "insulin", beim_oeffnen: { staende: V.W.insulinAlt.length + 1 } } : S.id ? eintrag(S.id) : null;
  const f = S.frage && { tu: S.frage.tu, womit: S.pen ?? null, nicht_gespeichert: !!S.nochmal, tun: null, titel: (S.nochmal && S.gefragt || S.frage).titel ?? null, text: (S.nochmal && S.gefragt || S.frage).text ?? null };
  return { version: 1, um: text(V, J), ansicht: S.ansicht, blatt: S.blatt, teile: [], bezug, frage: f, zeiten: Z, felder: F };
}

function stelleHer(V, i) {
  const J = V.JETZT, { zeiten: Z, felder: F, bezug: b } = i, T = V.TU, vor = s => s == null ? 0 : J - Math.floor(zeit(V, s) + 1e-6);
  const sekunden = s => { const t = s == null ? NaN : zeit(V, s); return t - Math.floor(t + 1e-6) > 1e-4 ? t : null; };      // null: gewählte volle Minute
  const id = b?.id ? nummer(b.id) : null, ziel = F.zeit_ziel, unten = i.blatt === "zeit" ? F.darunter ?? null : i.blatt;
  V.S = V.start({ ansicht: i.ansicht, blatt: unten });
  const eigene = Object.values(Z).filter(Boolean).map(s => [Math.floor(zeit(V, s) + 1e-6), abstandAus(s)]).filter(([t, ab]) => ab !== V.abstandUm(t, null));      // jeder Zeitpunkt bringt seinen Abstand selbst mit
  const mitFest = () => { if (eigene.length) V.S.fest = { ...V.S.fest, ...Object.fromEntries(eigene) }; };
  mitFest();
  if (b?.art === "eintrag" && ["eintragen", "essen", "fav", "favliste"].includes(unten)) { V.S.id = id; T.aendern(); V.S.blatt = unten; }
  else if (["eintrag", "pumpe", "fingertest"].includes(b?.art)) V.S.id = id;
  if (unten === "abbruch") { V.S.blatt = "eintrag"; T.abbruch(); V.S.standAb = V.S.standAb.split("|")[0] + "|" + Math.round(zeit(V, Z.beim_oeffnen)); }
  if (unten === "wert") { V.S.blatt = "werteblatt"; T.wert(b.name); }
  if (b?.art === "notiz") { T.notizoeffne(String(id)); V.S.blatt = unten; }
  if (unten === "arten") V.S.zurueck = "notiz";
  const S = V.S, gleich = { kh: "kh", dosis: "dosis", spaeter: "spaeter", std: "std", verz: "verz", rate: "rate", dauer: "dauer", prozent: "prozent", umstellung: "pumpe", hypo: "hypo", tempo: "tempo", essen_abstand: "essvor", art: "art", feld: "feld", frisch: "frisch", finger: "finger",
    notiztext: "notiztext", notizart: "notizart", favname: "favname", favg: "favg", menge: "menge", seite: "seite", tempo_von_selbst: "tempoAuto", feld_vorher: "feldAlt", favtempo: "favt", insulin_neu: "insulinNeu" };
  for (const [f, s] of Object.entries(gleich)) if (F[f] !== undefined) S[s] = F[f];
  S.hypoWar = F.hypo_war ?? false;
  if (F.essen_vorher) S.essAlt = [F.essen_vorher.tempo, F.essen_vorher.essen_abstand, F.essen_vorher.tempo_von_selbst];
  if (F.zeilen) S.zeilen = F.zeilen.map(([u, w]) => [+u.slice(0, 2) * 60 + +u.slice(3), w]);
  if (F.danach) S.danach = { blatt: F.danach.blatt, id: nummer(F.danach.id), offen: true };
  if (F.favid !== undefined) S.favid = F.favid && nummer(F.favid);
  if (unten === "fav") { const f = V.W.fav.find(f => f.id === S.favid); S.favAlt = JSON.stringify(f ? [f.n, f.g, f.t] : ["", S.kh ? +S.kh.replace(",", ".") || 0 : 0, S.tempo]); }
  if (Z.dosis_zeit !== undefined) S.mahl = { vor: vor(Z.dosis_zeit), essvor: F.dosis_essen_abstand, nur: vor(Z.essen_zeit_vorher) };
  if (Z.zeit_unter_pumpe !== undefined) S.davor = { art: F.art_unter_pumpe, vor: vor(Z.zeit_unter_pumpe) };
  if (Z.pumpe_zeit !== undefined) { S.vorPumpe = vor(Z.pumpe_zeit); S.umPumpe = sekunden(Z.pumpe_zeit); }
  if (Z.abgebrochen) S.abVor = vor(Z.abgebrochen);
  if (Z.gilt_seit !== undefined) S.seit = Z.gilt_seit && vor(Z.gilt_seit);
  if (Z.notiz_ende !== undefined) S.notizende = Z.notiz_ende && Math.round(zeit(V, Z.notiz_ende));
  const platz = zeitplatz({ ...S, blatt: unten });
  if (platz && Z[platz] !== undefined) S.vor = vor(Z[platz]);
  const um = sekunden(Z.dosis_zeit) ?? sekunden(Z.zeit_unter_pumpe) ?? sekunden(Z.zeit ?? Z.gemessen ?? Z.notiz_beginn) ?? (platz === "pumpe_zeit" ? null : sekunden(Z.im_zeitblatt));
  if (i.blatt === "zeit") {
    if (["eintrag", "notizende", "wert", "abbruch"].includes(ziel)) T.zeit(ziel);
    if (ziel === "ende") T.laeuft(String(id));
    if (ziel === "uhr") T.pumpenuhr("ja");
    if (["andere", "andereseit"].includes(ziel)) T.pumpenuhr("nein");
    if (ziel === "insulin") { V.S.blatt = "insulinblatt"; T.insulin(F.insulin_neu); }
    V.S.zeitVon = F.darunter ?? null;
    if (ziel === "andere") Object.assign(V.S, { vor: V.abstandUm(J) - F.pumpe_abstand, vorStart: V.abstandUm(J) - F.pumpe_abstand_beim_oeffnen });
    else V.S.vor = vor(Z.im_zeitblatt);
    if (ziel === "andereseit") { V.S.vor = V.abstandUm(J) - F.pumpe_abstand; T.zeitok(); V.S.vor = vor(Z.im_zeitblatt); }
    else if (ziel !== "andere" && Z.beim_oeffnen && ziel !== "abbruch") V.S.vorStart = vor(Z.beim_oeffnen);
    V.S.ansicht = i.ansicht;
  }
  V.S.um = um;
  V.S.meldung = "";
  mitFest();
  if (i.frage) {
    const { tu, titel, text: t, womit, nicht_gespeichert } = i.frage, von = KOMMT_VON[tu];
    if (womit) V.S.pen = womit;
    if (nicht_gespeichert) V.S.nochmal = true;
    if (von) { V.S.frage = V.vorschau(von, undefined, { frage: null, meldung: "" }).S.frage; V.S.frageVon = [von, undefined]; }
    else V.S.frage = { titel, text: t, ja: "Verstanden", nein: "Schließen", stil: "neutral", tu };
  }
}

// ---------- Tippen

const OHNE = ["raus", "sperren", "rein", "insel", "gesendet", "aussen", "modus", "design", "bildwahl", "bildweg", "iphone", "suchen", "vorbereiten", "zu", "verbinden", "schritt", "schrittzurueck"];
const knoepfe = V => {
  const html = V.S.frage ? V.frage(V.S.frage) : V.S.blatt ? V.blatt(V.S) : V.telefon(V.S);
  return [...html.matchAll(/<button\b[^>]*>/g)].map(m => m[0]).filter(b => !/\sdisabled/.test(b)).map(b => [b.match(/data-tu="(\w+)"/)?.[1], b.match(/data-w="([^"]*)"/)?.[1]]).filter(([tu]) => tu && !OHNE.includes(tu));
};
// Ist ein Teil wieder leer, läuft seine Uhrzeit wieder mit, und die Sekunden von vorhin gelten nicht mehr (6.1). In regeln.js bleiben sie am 25.12.2026 noch stehen
function leereSekunden(V) {
  const fest = V.festesFeld(V.S);
  if (zeitplatz(V.S) === "pumpe_zeit" ? !fest("vor", V.S.vor) : !fest("vorPumpe", V.S.vorPumpe)) V.S.umPumpe = null;
  if (zeitplatz(V.S) === "pumpe_zeit" ? !fest("davor.vor", V.S.davor?.vor) : !fest("vor", V.S.vor)) V.S.um = null;
}
// In S.fest zählt nur, was im Blatt gerade vorkommt. In regeln.js bleiben am 25.12.2026 auch Zeiten von vorhin stehen, dann hat eine Stunde in der Kurve dahinter den falschen Abstand
// Nach einem Neustart kennt die Seite nur die Uhrzeit, die dasteht, nicht die vom Öffnen der Uhrzeitwahl (`zeitAb`). Die Zeitzone kann nur eine andere sein, wenn beide denselben Abstand hatten
function raeumeZeiten(V) {
  const S = V.S;
  if (!S.fest) return;
  const da = [S.notizende, S.standAb && Math.round(+S.standAb.split("|")[1])];
  V.jedeZeit(S, (v, feld) => { if (S.blatt === "zeit" || !["vorStart", "vorAlt"].includes(feld)) da.push(V.JETZT - v); return v; });
  S.fest = Object.fromEntries(Object.entries(S.fest).filter(([t]) => da.includes(+t)));
  S.zeitAb = null;
}
function tippe(V, was) {
  tippeNur(V, was);
  raeumeZeiten(V);
}
function tippeNur(V, [tu, w]) {
  if (tu === "text") { V.S[w[0]] = w[1]; leereSekunden(V); V.merkUm(); return; }
  if (tu === "zeit weiter") { V.uhrGeht(V.JETZT + w); return; }
  if (tu === "reise") {      // vor.js trägt bei jedem Stand die gespeicherten Zeiten in FEST ein, danach sagt es der Seite die neue Zeitzone
    const alle = [...V.gespeichert().flatMap(V.zeitenVon)], sammle = (x, k) => { if (typeof x === "number") { if (/^(ab|seit|zeit|beginn|ende|bis)$/.test(k)) alle.push(x); } else if (x && typeof x === "object") Object.entries(x).forEach(([k, v]) => sammle(v, k)); };
    sammle({ ...V.W, offen: null });      // auch Werte, Insulin und Pumpenuhr
    alle.forEach(t => { if (!V.FEST.has(t)) V.FEST.set(t, V.abstandUm(t, null)); });
    V.uhrGeht(V.JETZT + 7);
    V.zoneNeu(w);
    return;
  }
  if (tu === "hinweis zur Uhr") { V.W.dazu = ["uhr_neu"]; return; }
  if (["ja", "nein"].includes(tu) && !V.S.frage) return;      // kam die feste Folge anders heraus, gibt es nichts zu beantworten
  const frage0 = V.S.frage;      // wie der Klick in regeln.js
  if (tu === "ja" && V.S.frage && !V.S.nochmal && V.S.frageVon) V.S.gefragt = { titel: V.S.frage.titel, text: V.S.frage.text };
  if (tu !== "ja" || !V.nochmalAnders()) V.FUEHRE(tu, w);
  if (V.S.frage && V.S.frage !== frage0 && tu !== "ja") V.S.frageVon = V.S.frage.ja && V.S.frage.tu !== "nichts" ? [tu, w] : null;
  leereSekunden(V);
  V.merkUm();
  V.S.meldung = "";
}
// Nach 0,4 Sekunden ist jeder Balken offen. Der Satz „Das hat sich gerade geändert“ kommt nach einem Neustart nicht noch einmal
// Die Uhrzeit, die im Blatt zu sehen ist, muss in der Sicherung stehen, auch als null (6.1). Fehlt sie, passt die Eingabe nicht
const passt = i => { const p = zeitplatz({ blatt: i.blatt, zeitVon: i.felder.darunter, art: i.felder.art }); return (!p || i.zeiten[p] !== undefined) && (i.blatt !== "zeit" || i.felder.zeit_ziel === "andere" || i.zeiten.im_zeitblatt !== undefined); };
const bild = V => V.telefon({ ...V.S, offen: true, frage: V.S.frage && { ...V.S.frage, neu: false } })
  + ((zeitplatz(V.S) || V.S.blatt === "zeit" && V.S.ziel === "ende") && V.festesFeld(V.S)("vor", V.S.vor) ? text(V, V.genau(V.JETZT - V.S.vor)) : "");      // dazu die Uhrzeit mit den Sekunden, die hinüberginge

// Zeitzonen wie in `uhr.zonen`: die jetzige zuerst, dann die übrigen
const ZUERICH = { zone: "Europe/Zurich", abstaende: [{ ab: -Infinity, abstand: 60 }] }, NEW_YORK = { zone: "America/New_York", abstaende: [{ ab: -Infinity, abstand: -300 }] }, TOKIO = { zone: "Asia/Tokyo", abstaende: [{ ab: -Infinity, abstand: 540 }] };
const REISEN = [[NEW_YORK, ZUERICH], [ZUERICH, NEW_YORK], [TOKIO, ZUERICH, NEW_YORK]];
// Womit eine Folge beginnt. Reiner Zufall käme zu selten in die hinteren Blätter
const PAUSE = [["eintragen"], ["art", "Pumpe"], ["pumpe", "Pausiert"], ["fragen"], ["ja"], ["zeit weiter", 47]];
const MAHL = [["eintragen"], ["taste", "4"], ["taste", "5"], ["feld", "dosis"], ["taste", "4"]];
const ANFANG = [
  // Pflichtfälle: die Uhrzeit der Dosis über „Nur Essen“ hinweg, „Abbrechen“ im Blatt „Essen“, der Schalter „Gegen Unterzucker“, die andere Hälfte unter „Pumpe“
  [...MAHL, ["zeit", "eintrag"], ["vor", "-60"], ["zeitok"], ["essen"], ["essvor", "30"], ["essenok"], ["art", "Nur Essen"], ["art", "Mahlzeit"]],
  [["oeffne", "1"], ["aendern"], ["essen"], ["essvor", "-30"], ["essenok"], ["art", "Nur Essen"], ["zeit", "eintrag"], ["vor", "-5"], ["zeitok"], ["art", "Korrektur"]],
  [...MAHL, ["essen"], ["tempo", "langsam"], ["essvor", "20"], ["essenok"], ["essen"], ["tempo", "schnell"], ["essvor", "5"], ["essenzurueck"], ["essen"]],
  [["eintragen"], ["art", "Nur Essen"], ["taste", "9"], ["hypo"], ["tempo", "normal"], ["art", "Mahlzeit"], ["art", "Nur Essen"]], [["eintragen"], ["art", "Nur Essen"], ["taste", "9"], ["hypo"], ["art", "Mahlzeit"], ["art", "Nur Essen"], ["hypo"]],
  [...MAHL, ["zeit", "eintrag"], ["vor", "-20"], ["zeitok"], ["art", "Nur Essen"], ["art", "Pumpe"], ["pumpe", "Pausiert"], ["art", "Korrektur"], ["art", "Pumpe"], ["fragen"], ["ja"]],
  [...MAHL, ["essen"], ["favliste"], ["favoeffne", "1"], ["favtempo", "langsam"], ["zuessen"], ["ja"], ["essenok"], ["taste", "2"]],
  [["pumpenuhrblatt"], ["pumpenuhr", "nein"], ["vor", "+5"], ["zeit weiter", 9], ["vor", "-5"], ["zeitzurueck"]], [["werteblatt"], ["wert", "Basalrate"], ["taste", "2"], ["zeit", "wert"], ["vor", "-30"], ["zeitok"], ["wertspeichern"]],
  [...MAHL, ["reise", REISEN[0]], ["zeit", "eintrag"], ["vor", "+5"], ["zeitok"], ["art", "Nur Essen"], ["fragen"]], [["reise", REISEN[0]], ["oeffne", "1"], ["aendern"], ["zeit", "eintrag"], ["vor", "-60"], ["zeitok"]],
  [["eintragen"]], [["eintragen"], ["taste", "4"], ["taste", "5"], ["feld", "dosis"], ["taste", "4"]], [["oeffne", "5"], ["aendern"]], [["oeffne", "5"], ["abbruch"]], [["oeffne", "1"], ["aendern"]], [["oeffne", "2"], ["aendern"]],
  [["notiz"], ["notizart", "krank"], ["zeit", "eintrag"], ["vor", "60"], ["zeitok"], ["zeit", "notizende"], ["vor", "+5"], ["zeitok"], ["zeit weiter", 9], ["reise", REISEN[0]]],
  [["notiz"]], [["notiz"], ["notizart", "sport"], ["zeit", "eintrag"], ["vor", "-30"], ["zeitok"]], [["fingertest"]], [["oeffne", "1"], ["notiz"]],
  [["werteblatt"], ["wert", "Basalrate"]], [["werteblatt"], ["wert", "Korrekturbereich"]], [["insulinblatt"], ["insulin", "Fiasp"]], [["insulinblatt"]], [["pumpenuhrblatt"], ["pumpenuhr", "nein"]], [["pumpenuhrblatt"], ["pumpenuhr", "ja"]],
  [...PAUSE, ["laeuft"]], [...PAUSE, ["eintragen"], ["taste", "3"]], [["hinweis zur Uhr"], ["pumpenuhr", "nein"]], [["eintragen"], ["taste", "6"], ["art", "Pumpe"], ["pumpe", "Weniger"]], [["eintragen"], ["essen"], ["favliste"], ["favoeffne", "1"]], [["eintragen"], ["taste", "8"], ["essen"], ["favneu"]]
];
const [von, bis, ziel] = [+(process.argv[2] ?? 1), +(process.argv[3] ?? 150), process.argv[4]];
let tipps = 0, neustarts = 0, fehler = 0;
const blaetter = {}, proben = [];
for (let lauf = von; lauf <= bis; lauf++) {
  let z = lauf * 7919 + 17;
  const wuerfel = n => (z = (z * 1103515245 + 12345) % 2147483648) % 65536 % n;
  const A = lade(), B = lade(), weg = [];
  for (let k = 0; k < 60; k++) {
    let l = knoepfe(A);
    const anfang = ANFANG[lauf % ANFANG.length][k];
    if (A.S.blatt && !A.S.frage && wuerfel(A.S.blatt === "notiz" ? 2 : 5)) l = l.filter(([tu]) => !["abbrechen", "blattzurueck", "zeitzurueck", "zu", "fertig"].includes(tu));      // sonst ist das Blatt gleich wieder zu
    if (!A.S.blatt && !A.S.frage && wuerfel(3)) l = l.filter(([tu]) => ["eintragen", "notiz", "oeffne", "fingertest", "laeuft", "werteblatt", "pumpenuhrblatt", "insulinblatt", "tab", "notizoeffne"].includes(tu));
    if (!A.S.blatt && !A.S.frage) l = l.filter(([tu]) => !["notiz", "notizoeffne"].includes(tu) || wuerfel(8) === 0);
    const arten = [...new Set(l.map(([tu]) => tu))], tu = arten[wuerfel(arten.length)];      // zuerst welcher Knopf, dann welcher davon. Sonst tippt der Zufall fast nur Ziffern
    l = l.filter(x => x[0] === tu);
    let was = wuerfel(12) === 0 ? ["zeit weiter", 1 + wuerfel(30)] : l.length ? l[wuerfel(l.length)] : ["abbrechen"];
    if (A.S.blatt === "notiz" && !A.S.frage && wuerfel(4) === 0) was = ["text", ["notiztext", ["Laufen.", "Kurve weg", ""][wuerfel(3)]]];
    if (A.S.blatt === "fav" && !A.S.frage && wuerfel(3) === 0) was = ["text", ["favname", ["Reis", "Pizza groß"][wuerfel(2)]]];
    if (wuerfel(45) === 0) was = ["reise", REISEN[wuerfel(3)]];
    if (anfang) was = anfang;
    weg.push(was);
    tippe(A, was);
    tippe(B, was);
    tipps++;
    const i = sichere(B);
    if (i) {
      neustarts++;
      const art = i.blatt === "zeit" ? "zeit: " + i.felder.zeit_ziel : i.blatt ?? "nur Fenster";
      blaetter[art] = (blaetter[art] || 0) + 1;
      if (ziel && blaetter[art] <= 25) proben.push(i);
      if (!passt(i)) throw Error("Die sichtbare Uhrzeit fehlt: " + JSON.stringify(i));
      for (const k of ["zeit", "pumpe_zeit", "gemessen", "notiz_beginn", "im_zeitblatt"]) if (i.zeiten[k] !== undefined && zeitplatz(B.S) === k && passt({ ...i, zeiten: { ...i.zeiten, [k]: undefined } })) throw Error(`Ohne ${k} fällt es nicht auf`);
      stelleHer(B, JSON.parse(JSON.stringify(i)));
    }
    if (bild(A) !== bild(B)) {
      fehler++;
      if (fehler <= 8) {
        const a = bild(A), b = bild(B);
        let j = 0;
        while (a[j] === b[j]) j++;
        console.log(`Lauf ${lauf}, nach ${weg.slice(-8).map(x => (x[0] === "reise" ? ["reise", x[1][0].zone] : x).filter(y => y !== undefined).join(" ")).join(" > ")}\n   ohne Neustart: …${a.slice(Math.max(0, j - 60), j + 90)}\n   mit Neustart:  …${b.slice(Math.max(0, j - 60), j + 90)}`);
      }
      break;
    }
  }
}
if (ziel) fs.writeFileSync(ziel, JSON.stringify(proben));
console.log("Wieder aufgebaut:", Object.entries(blaetter).sort((a, b) => b[1] - a[1]).map(([k, v]) => `${k} ${v}`).join(", "));
console.log(`${bis - von + 1} Tippfolgen, ${tipps} Tipps, ${neustarts} Neustarts: ${fehler ? fehler + " Folgen mit anderem Bildschirm" : "der Bildschirm war jedes Mal derselbe"}`);
process.exit(fehler ? 1 : 0);
