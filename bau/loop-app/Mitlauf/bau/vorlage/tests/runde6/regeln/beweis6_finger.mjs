// Fingertest: Loop nimmt ihn, wenn er beim RECHNEN (jetzt) höchstens 15 Minuten alt ist (LoopDataManager.swift:1249). Die Vorlage misst bis zur DOSIS.
import { pathToFileURL } from 'node:url'; import { join } from 'node:path';
const { beweis } = await import(pathToFileURL(join(import.meta.dirname, '../../beweise/lauf.mjs')).href);
await beweis('Fingertest 25 Minuten alt', `
lage("alt"); k("fingertest"); tipp("162"); k("zeit","eintrag"); for (let i=0;i<5;i++) k("vor","+5"); k("zeitok"); k("fingerok"); await w(900);
k("eintragen"); k("art","Korrektur"); tipp("1"); k("zeit","eintrag"); k("vor","15"); k("zeitok"); k("fragen"); k("ja"); await w(900);
const e = W.eintraege.find(e => e.typ === "Korrektur" && e.id > 10);
pruefe("Fingertest um 12:16, Dosis um 12:26, eingetragen und gerechnet um 12:41", "kein Vergleich, der Wert ist 25 Minuten alt", "Loop " + e.loop + ", Grund " + e.grund, e.loop == null);
`);
