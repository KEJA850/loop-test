import { beweis } from './lauf.mjs';
await beweis('tag-5: Uhrzeit eines abgebrochenen Bolus zweimal verstellt, die Abbruchzeit wandert', `
lage("normal");W.eintraege=[];zeichne();mahl(45,"6",60,{verz:["3","2"]});fertig();pumpe("Pausiert",20);wieder(0);
k("tab","verlauf");const id=W.eintraege.find(e=>e.du).id;k("oeffne",id);k("abbruch");const vorschlag=zeitVon(JETZT-S.abVor);tipp("4");k("abbruchok");
k("oeffne",id);k("aendern");k("zeit","eintrag");k("vor","+5");k("vor","+5");k("zeitok");k("zeit","eintrag");k("vor","-5");k("zeitok");k("fragen");k("ja");
const d=datenDatei().eintraege[0].verzoegert.abgebrochen.slice(11,16);k("oeffne",id);const b=blattText();
pruefe("Pause und Abbruch um 12:21, Beginn von 11:41 auf 11:31, dann auf 11:36 gestellt","Abbruch bleibt 12:21","eingetragen "+vorschlag+", danach "+d,d==="12:21");
pruefe("Eintrag danach","kein „Noch offen“",b.match(/Noch offen.*?“\\./)?.[0]||"nichts offen",!/Noch offen/.test(b));
`);
