import { beweis } from './lauf.mjs';
await beweis('Zucker TIEF: App sagt "keinen laufenden Bolus abbrechen"', `
const verbot=/keinen laufenden Bolus abbrechen/;
lage("normal");dosis("45","4");k("fragen");k("ja");await w(450);pruefe("Zucker 122: Hinweis ohne das Verbot","Ändere wegen dieser Zahl nichts, nichts über Abbrechen",blattText().slice(0,200),/Ändere wegen dieser Zahl nichts/.test(blattText())&&!verbot.test(blattText()));
for(const [l,n] of [["tief","Sensor zeigt TIEF"],["sinkt","80 mg/dL, sinkt schnell"]]){lage(l);dosis("45","4");k("fragen");k("ja");await w(450);pruefe(n+", 45 g und 4 IE eingetragen","Kein Satz, der das Abbrechen eines Bolus verbietet",blattText().slice(0,330),!verbot.test(blattText()));}
lage("alt");k("fingertest");tipp("45");k("fingerok");dosis("45","4");k("fragen");k("ja");await w(450);pruefe("Fingertest 45 mg/dL, dann 45 g und 4 IE eingetragen","Kein Satz, der das Abbrechen eines Bolus verbietet",blattText().slice(0,330),!verbot.test(blattText()));`);
