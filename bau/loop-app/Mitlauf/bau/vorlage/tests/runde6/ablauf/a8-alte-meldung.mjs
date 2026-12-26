import { beweis } from './lauf.mjs';
await beweis('Kurze Meldung wandert in das nächste Blatt', `
lage("normal");k("tab","einstellungen");k("werteblatt");k("wert","Korrekturfaktor");tipp("43");k("zeit","wert");k("zeitok");k("wertspeichern");k("ja");await w(500);k("wert","Maximaler Bolus");tipp("8");
pruefe("Korrekturfaktor gespeichert, dann Maximaler Bolus geöffnet und 8 getippt, noch nicht gespeichert","kein 'Wert gespeichert' über der 8",blattText().slice(0,130),!/Wert gespeichert/.test(blattText()));
lage("normal");k("tab","verlauf");k("oeffne",3);k("loeschen");k("ja");await w(500);k("oeffne",1);
pruefe("Mahlzeit von 07:20 gelöscht, dann Mahlzeit von 10:42 geöffnet","kein 'Gelöscht' über der Mahlzeit von 10:42",blattText().slice(0,120),!/Gelöscht/.test(blattText()));`);
