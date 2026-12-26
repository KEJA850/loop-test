/* Nur in der App, steht hinter regeln.js: Macht aus jeder Aktion den Auftrag an den Kern (bau/bruecke.md, Abschnitt 3), wartet auf die Antwort (3.3 und 4.3)
   und sichert die angefangene Eingabe (6). Was danach dasteht, rechnen die Regeln selbst aus (vorschau). Hier steht keine Regel und kein Satz ein zweites Mal. */

const SEITENFASSUNG = "SEITE-OHNE-BAU";      // setzt bauen.mjs ein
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
