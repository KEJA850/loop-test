import { beweis } from './lauf.mjs';
await beweis('"Zurück" verwirft getippte Werte ohne Rückfrage', `
lage("normal");k("tab","einstellungen");k("werteblatt");k("wert","Basalrate");k("feld","0");tipp("0,7");k("feld","1");tipp("0,85");k("blattzurueck");
pruefe("Zwei neue Basalraten getippt, dann Zurück",'Rückfrage "verwerfen?" wie bei Einträgen',S.frage?S.frage.titel:"keine Rückfrage, Liste zeigt wieder "+wertText("Basalrate"),!!S.frage);
lage("normal");k("tab","verlauf");k("oeffne",5);k("abbruch");tipp("4,5");k("blattzurueck");
pruefe("Abgebrochene Menge getippt, dann Zurück",'Rückfrage "verwerfen?"',S.frage?S.frage.titel:"keine Rückfrage",!!S.frage);`);
