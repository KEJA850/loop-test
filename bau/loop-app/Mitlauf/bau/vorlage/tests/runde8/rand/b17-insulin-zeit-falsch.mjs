import { beweis } from './lauf.mjs';
await beweis('Insulin gewechselt, aber mit der falschen Uhrzeit notiert: Der Wechsel lässt sich nicht berichtigen und steht nirgends', `
const ins=()=>datenDatei().insulin.map(i=>i.name+" ab "+i.ab.slice(5,16)).join(" | ");
lage("normal");k("tab","einstellungen");k("insulinblatt");k("insulin","Fiasp");k("zeitok");k("ja");sag("Notiert mit der Vorgabe „jetzt“:",ins());
const zeile=(txt().match(/Insulin in der Pumpe .{0,30}/)||[""])[0];k("insulinblatt");const blatt1=blattText();
pruefe("Einstellungen und Blatt „Insulin“ nach dem Wechsel","sagen, seit wann, wie bei „Uhr an der Pumpe“ (seit …) und bei den Werten (Zuletzt geändert …)",zeile+" | "+blatt1.slice(0,120),/seit|zuletzt|gewechselt/i.test(zeile+blatt1));
k("insulin","Fiasp");const da=S.blatt;
pruefe("Gewechselt hat sie schon gestern. Sie tippt nochmal auf „Fiasp“, um die Zeit zu berichtigen","Die Frage „Gewechselt um“ kommt wieder (wie bei Werten und Pumpenuhr)","Blatt: "+da+", in der Datei weiter: "+ins(),da==="zeit");
// Vergleich: Bei einem Wert geht es
if(S.blatt==="zeit")k("zeitzurueck");k("blattzurueck");k("werteblatt");k("wert","Maximaler Bolus");k("zeit","wert");k("zeitok");k("wertspeichern");k("ja");k("wert","Maximaler Bolus");k("zeit","wert");k("vor","+1440");k("zeitok");const geht=!q("wertspeichern").disabled;sag("Zum Vergleich, gleicher Wert mit anderer Zeit speicherbar:",geht);`);
