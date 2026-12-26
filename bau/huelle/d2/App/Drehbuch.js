// Ein Tipp in der Seite wie von Hand, für Lauf D2 und für probe/. Angaben: was (JSON), siehe Drehbuch.swift
// Gibt zurück: "" (getan), "noch nicht" (später noch einmal) oder den Zustand
const schritt = JSON.parse(was);
const T = document.getElementById("telefon");
const text = () => T.innerText.replace(/\s+/g, " ").trim();
switch (schritt.art) {
  case "tippe": {
    // Gibt es ihn zweimal, zählt der vordere. Der dahinter ist gesperrt
    const alle = [...T.querySelectorAll(`[data-tu="${schritt.tu}"]`)].filter(e => schritt.w == null || e.dataset.w === schritt.w);
    const knopf = alle.find(e => !e.closest("[inert]"));
    if (!knopf || knopf.disabled || performance.now() < sperrBis) return "noch nicht";
    knopf.click();
    return "";
  }
  case "schreibe": {
    const feld = T.querySelector(`[data-eingabe="${schritt.tu}"]`);
    if (!feld) return "noch nicht";
    feld.focus();
    feld.value = schritt.w;
    feld.dispatchEvent(new Event("input", { bubbles: true }));
    return "";
  }
  case "text": return text().includes(schritt.w) ? "" : "noch nicht";
  case "zeige": return JSON.stringify({ text: text().slice(0, 1500), blatt: S.blatt, frage: S.frage?.titel ?? null, hoehe: innerHeight, gerollt: scrollY });
  default: return "unbekannt: " + schritt.art;
}
