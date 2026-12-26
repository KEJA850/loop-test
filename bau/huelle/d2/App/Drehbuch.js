// Ein Schritt in der Seite wie von Hand, für Lauf D2 und für probe/. Angaben: was (JSON), siehe Gespielt/Drehbuch.swift
// Gibt zurück: "" (getan), "noch nicht …" (später noch einmal) oder ein JSON (Zustand, Messung)
const schritt = JSON.parse(was);
const T = document.getElementById("telefon");
const text = () => T.innerText.replace(/\s+/g, " ").trim();
// Gerade erst geladen, wartet auf eine Antwort oder ist kurz taub: Dann sagt der Bildschirm noch nichts
const bereit = () => BEREIT && !SENDET && performance.now() >= sperrBis;
const tippe = (tu, w) => {
  // Gibt es ihn zweimal, zählt der vordere. Der dahinter ist gesperrt
  const alle = [...T.querySelectorAll(`[data-tu="${tu}"]`)].filter(e => w == null || e.dataset.w === w);
  const knopf = alle.find(e => !e.closest("[inert]"));
  if (!bereit() || !knopf || knopf.disabled) return "noch nicht";
  knopf.click();
  return "";
};
// Was auf diesem Bildschirm nicht passt, leer heißt gut. Dieselben Regeln wie bei der Vorlage (tests/runde22/schrift/messen.js)
const maengel = () => {
  const liste = [], R = T.getBoundingClientRect(), rect = e => e.getBoundingClientRect();
  const sag = (was, e) => liste.push(was + ": " + (e.innerText || e.ariaLabel || e.className || "").toString().replace(/\s+/g, " ").trim().slice(0, 34));
  const da = e => e.getClientRects().length && !e.closest("[inert]") && !e.closest(".vorlesen") && !e.closest(".strich");
  const alle = [...T.querySelectorAll("button,input,textarea,h3,h4,p,b,span,small,label,li")].filter(e => da(e) && !e.matches(".deckel,.umschalter"));
  for (const e of alle) {
    const r = rect(e);
    if (r.width < 2) continue;
    if (r.left < R.left - 1 || r.right > R.right + 1) sag("ragt seitlich hinaus", e);
    if (!e.matches("textarea,input") && getComputedStyle(e).display !== "inline" && e.scrollWidth > e.clientWidth + 2 && !e.closest("svg")) sag("Text breiter als sein Feld", e);
    if (e.matches("button") && e.scrollHeight > e.clientHeight + 3 && !e.querySelector("svg")) sag("Text höher als sein Knopf", e);
  }
  // Nur Geschwister, der Fuß schwebt absichtlich über dem Rest
  const knoepfe = alle.filter(e => e.matches("button") && !e.closest(".fuss"));
  knoepfe.forEach((e, i) => {
    for (const f of knoepfe.slice(i + 1)) {
      if (e.parentElement !== f.parentElement) continue;
      const a = rect(e), c = rect(f);
      if (Math.min(a.right, c.right) - Math.max(a.left, c.left) > 2 && Math.min(a.bottom, c.bottom) - Math.max(a.top, c.top) > 2) sag("überdeckt", e);
    }
  });
  const frage = T.querySelector(".frage"), blatt = T.querySelector(".blatt"), fuss = T.querySelector(".fuss"), rollt = blatt?.classList.contains("rollt");
  const innen = (e, oben, unten) => rect(e).top >= oben - 1 && rect(e).bottom <= unten + 1;
  const tasten = blatt?.querySelector(".tasten"), mitTasten = tasten?.getClientRects().length;
  // Zwischen Kopf und Ziffern (oder Fuß) ist frei
  const frei = () => {
    if (frage) return [rect(frage).top, rect(frage).bottom];
    if (blatt) {
      const aktion = blatt.querySelector(":scope > .aktion");
      const oben = Math.max(...[...blatt.querySelectorAll(":scope > .blattkopf,:scope > .test,:scope > .meldezeile")].map(e => rect(e).bottom));
      return [oben, aktion && !rollt ? rect(aktion).top : mitTasten ? rect(tasten).top : R.bottom];
    }
    const test = T.querySelector(":scope > .test");
    return [test ? rect(test).bottom : R.top, fuss ? rect(fuss.firstElementChild).top : R.bottom];
  };
  const rollbar = e => {
    for (let p = e.parentElement; p && p !== T.parentElement; p = p.parentElement) if (/auto|scroll/.test(getComputedStyle(p).overflowY) && p.scrollHeight > p.clientHeight + 1) return p;
    return null;
  };
  // Rollen wie mit dem Finger: Kommt es ganz zwischen Kopf und Ziffern?
  const erreichbar = e => {
    const [oben, unten] = e.closest(".tasten,.fuss,.blattkopf") || e.closest(".aktion") && !rollt ? [R.top, R.bottom] : frei();
    if (innen(e, oben, unten)) return true;
    const p = rollbar(e);
    if (!p) return false;
    const vorher = p.scrollTop;
    // Etwas Abstand zum Kopf, wenn dafür Platz ist
    p.scrollTop += rect(e).top - oben - Math.max(0, Math.min(4, (unten - oben - rect(e).height) / 2));
    const gut = innen(e, oben, unten) || rect(e).height > unten - oben && rect(e).top <= oben + 6;
    p.scrollTop = vorher;
    return gut;
  };
  for (const e of [...T.querySelectorAll("button,input,textarea,.warn,.fehlt")].filter(da)) if (!e.closest(".aussen") && e.offsetHeight && !erreichbar(e)) sag("nicht erreichbar", e);
  if (mitTasten && !frage) {
    if (rect(tasten).bottom > R.bottom + 1) sag("Ziffern ragen unten hinaus", tasten);
    const feld = blatt.querySelector(".feld[aria-pressed=true]"), [oben, unten] = frei();
    const kern = feld && rect(feld).height + 12 > unten - oben && feld.querySelector("b") || feld;
    if (kern && !innen(kern, oben, unten)) sag("gewähltes Feld nicht zu sehen", feld);
    if (unten - oben < 90) sag("neben den Ziffern nur " + Math.round(unten - oben) + " px frei", tasten);
  }
  if (frage && (rect(frage).top < R.top - 1 || rect(frage).bottom > R.bottom + 1)) sag("Rückfrage ragt hinaus", frage);
  for (const e of [...T.querySelectorAll("button")].filter(da)) if (!e.closest(".aussen") && (rect(e).height < 43.5 || rect(e).width < 43.5) && !e.matches(".insel")) sag("Knopf unter 44 px", e);
  return [...new Set(liste)];
};
// Am Gerät, wie es ist, und in derselben Schrift so groß wie auf den zwei kleinsten: iPhone SE, und iPhone SE mit größerer Anzeige
const vermesse = name => {
  const messungen = [null, [375, 667], [320, 568]].filter(g => !g || g[0] < innerWidth || g[0] === innerWidth && g[1] < innerHeight).map(g => {
    const vorher = T.style.cssText;
    if (g) T.style.cssText += `;inset:0 auto auto 0;width:${g[0]}px;height:${g[1]}px;--oben:20px;--unten:0px`;
    if (neueGroesse()) neuVermessen();
    const m = maengel(), wo = [T.offsetWidth, T.offsetHeight];
    if (g) { T.style.cssText = vorher; if (neueGroesse()) neuVermessen(); }
    return { breite: wo[0], hoehe: wo[1], geraet: !g, anzahl: m.length, maengel: m.slice(0, 8) };
  });
  return JSON.stringify({ name, titel: vorne().titel, schrift: parseFloat(getComputedStyle(document.documentElement).fontSize), messungen });
};
// Was sich noch bewegt, ist noch nicht da, wo es hingehört
const bewegtSich = () => T.getAnimations({ subtree: true }).some(a => a.playState === "running" && a.effect.getComputedTiming().endTime !== Infinity);
// Welcher Bildschirm ist vorne: Rückfrage, Blatt oder einer der vier mit Reiter
const glatt = t => (t ?? "").replace(/\u00ad/g, "").replace(/\s+/g, " ").trim();
const vorne = () => {
  const oben = T.querySelector(".frage") ?? T.querySelector(".blatt"), reiter = T.querySelector('.tabs [aria-current="page"]');
  return { titel: glatt((oben ?? T).querySelector("h3")?.textContent), reiter: oben ? null : glatt(reiter?.textContent), inhalt: glatt((oben ?? T).innerText) };
};
// Steht wirklich dieser Bildschirm da, fertig? "" heißt ja. Ohne Titel gilt es nie
const steht = (titel, inhalt) => {
  const v = vorne();
  if (!bereit() || bewegtSich()) return "noch nicht fertig";
  if (!titel || v.titel !== titel || v.reiter !== null && v.reiter !== titel) return `noch nicht, vorne steht „${v.titel}“${v.reiter === null ? "" : `, Reiter „${v.reiter}“`}`;
  return inhalt && !v.inhalt.includes(inhalt) ? `noch nicht, es fehlt „${inhalt}“` : "";
};
// Ein kleiner Streifen am linken Rand mit einer Zahl: blau, vier Felder (pink 1, grün 0), blau. Ist er auf dem Foto, ist es so neu wie die Seite (UITests/Marke.swift)
const setzeMarke = zahl => {
  const farben = ["#00f", ...[8, 4, 2, 1].map(b => zahl & b ? "#f0f" : "#0f0"), "#00f"];
  const marke = document.getElementById("d2-marke") ?? document.body.appendChild(Object.assign(document.createElement("i"), { id: "d2-marke" }));
  marke.style.cssText = `position:fixed;left:0;top:40%;width:4px;height:24px;z-index:2147483647;pointer-events:none;background:linear-gradient(${farben.map((f, i) => `${f} ${i * 4}px ${i * 4 + 4}px`).join()})`;
};
switch (schritt.art) {
  case "tippe": return tippe(schritt.tu, schritt.w);
  // Steht eine Frage da? Das weiß nur die Seite, geraten wird es nie
  case "ja?": return !bereit() ? "noch nicht" : S.frage ? tippe("ja") : "";
  case "schreibe": {
    const feld = T.querySelector(`[data-eingabe="${schritt.tu}"]`);
    if (!feld) return "noch nicht";
    feld.focus();
    feld.value = schritt.w;
    feld.dispatchEvent(new Event("input", { bubbles: true }));
    return "";
  }
  case "text": return text().includes(schritt.w) ? "" : "noch nicht";
  case "ohne": return bereit() && !text().includes(schritt.w) ? "" : "noch nicht";
  // Erst nachsehen, dann messen. Was hier zuletzt stand, muss auch beim Foto noch dastehen
  case "steht": case "messen": {
    const nein = steht(schritt.titel, schritt.inhalt);
    if (nein) return nein;
    window.d2Steht = [schritt.titel, schritt.inhalt];
    return schritt.art === "steht" ? "" : vermesse(schritt.w);
  }
  // Ab jetzt springt alle paar Millisekunden die Minute um, vor und wieder zurück. Jedes Mal ändert sich „Jetzt, 08:53“ im Blatt
  case "stoere": {
    if (!bereit()) return "noch nicht";
    if (window.d2Stoerung) return "";
    const echt = Date.now.bind(Date);
    let vor = 0;
    Date.now = () => echt() + vor;
    window.d2Stoerung = setInterval(() => { vor = 60000 - vor; stelleUhr(); zeichneBald(); }, +schritt.w);
    return "";
  }
  // Für die Tests mit echten Fingern: Wo liegen Tasten und Felder, und was steht darin? Orte sind Mitten, gemessen ab der linken oberen Ecke der Webansicht
  // Über die Bedienungshilfen fand XCTest die Felder nicht (Lauf 51927861612)
  case "tasten": {
    const orte = {};
    for (const e of T.querySelectorAll('[data-tu="taste"], [data-tu="feld"]')) {
      const r = e.getBoundingClientRect(), x = r.x + r.width / 2, y = r.y + r.height / 2;
      // Nur was dort wirklich obenauf liegt, trifft auch der Finger
      if (document.elementFromPoint(x, y)?.closest("[data-tu]") === e) orte[e.dataset.w] = [x, y];
    }
    return JSON.stringify({ kh: S.kh ?? "", dosis: S.dosis ?? "", orte });
  }
  case "marke": {
    const nein = steht(...window.d2Steht ?? []);
    if (!nein) setzeMarke(+schritt.w);
    return nein;
  }
  case "zeige": return JSON.stringify({ text: text().slice(0, 1500), blatt: S.blatt, frage: S.frage?.titel ?? null, hoehe: innerHeight, gerollt: scrollY });
  default: return "unbekannt: " + schritt.art;
}
