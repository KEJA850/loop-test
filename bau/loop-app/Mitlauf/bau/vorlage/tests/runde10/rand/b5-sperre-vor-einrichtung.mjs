// T24 und Abschnitt 7: Bis Schritt 4 fertig ist, steht nichts von Loop Test auf dem Sperrbildschirm. In der Vorlage steht die Karte schon bei „Willkommen“ da
import { beweis } from './lauf.mjs';
const verlangt = true;
await beweis('Erster Start, „Willkommen“, iPhone gesperrt (T24 verlangt „aus“: ' + verlangt + ')', `
document.querySelector('#sprung [data-i="0"]').click();k("raus");const i=!!T.querySelector("button.insel");k("sperren");const s=T.querySelector(".sperrkarte")?.innerText.replace(/\\s+/g," ")||"nichts";
pruefe("Sperrbildschirm","nichts",s,!${verlangt}||s==="nichts");pruefe("neben der Kamera","nichts",i?"Anzeige „– –“":"nichts",!${verlangt}||!i);
`);
