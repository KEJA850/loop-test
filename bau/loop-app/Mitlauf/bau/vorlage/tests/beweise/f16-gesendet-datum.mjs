import { beweis } from './lauf.mjs';
await beweis('Zwei Seiten nennen verschiedene Tage fürs letzte Senden', `
lage("senden");const a=txt().match(/zuletzt (am \\d+\\. \\w+)/)?.[1];k("tab","daten");const b=txt().match(/Zuletzt gesendet (am \\d+\\. \\w+)/)?.[1];
pruefe("Situation Drei Tage nichts gesendet","gleiches Datum auf Heute und Daten","Heute: "+a+", Daten: "+b,a===b);`);
