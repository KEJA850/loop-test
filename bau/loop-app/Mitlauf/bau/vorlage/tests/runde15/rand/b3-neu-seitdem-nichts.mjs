// Noch nie gesendet: „Neu seitdem“ sagt „nichts“, obwohl alles noch auf dem iPhone liegt, auch ein eben geänderter Wert
import { beweis } from './lauf.mjs';
await beweis('Daten am ersten Tag', `
const zeile=()=>txt().match(/Zuletzt gesendet (.*?) Neu seitdem (.*?) Bitte/).slice(1).join(" | ");
lage("leer");k("tab","daten");let z1=zeile();pruefe("noch nie gesendet, 36 Zuckerwerte und ihre Werte liegen da","noch nie | alles",z1,!/nichts/.test(z1));
k("tab","einstellungen");k("werteblatt");k("wert","Korrekturfaktor");tipp("50");k("zeit","wert");k("zeitok");k("wertspeichern");k("ja");k("blattzurueck");k("tab","daten");z1=zeile();pruefe("danach einen Wert geändert","noch nie | alles oder Änderungen",z1,!/nichts/.test(z1));
`);
