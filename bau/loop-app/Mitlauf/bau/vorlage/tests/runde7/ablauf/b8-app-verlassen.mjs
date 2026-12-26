import { beweis } from './lauf.mjs';
await beweis('App kurz verlassen: Getipptes ist ohne Frage und ohne Hinweis weg', `
lage("tief");const rat=/Schau in die Dexcom-App/.test(txt());dosis("45","4");k("raus");k("rein");
pruefe("Sensor TIEF, 45 g und 4 IE getippt, kurz in die Dexcom-App ("+(rat?"das rät die App selbst":"")+"), zurück","Eingabe ist noch da","Blatt: "+S.blatt+", Gramm: '"+S.kh+"', Dosis: '"+S.dosis+"', Hinweis: '"+S.meldung+"'",S.kh==="45"&&S.dosis==="4");
lage("fehler");dosis("45","4");k("fragen");k("ja");const f=S.frage.titel;k("raus");k("rein");const da=W.eintraege.some(e=>e.id>10);
pruefe("Speichern klappt nicht ('"+f+"'), sie verlässt die App und kommt zurück","Die Dosis ist noch da oder die App sagt, dass sie fehlt","Eintrag da: "+da+", Blatt: "+S.blatt+", Frage: "+S.frage,da||S.frage||S.kh==="45");
lage("normal");k("notiz");S.notiztext="Kurve war weg";zeichne();k("raus");k("rein");pruefe("Notiz geschrieben, App kurz verlassen","Text ist noch da","Blatt: "+S.blatt+", Text: '"+S.notiztext+"'",S.notiztext!=="");`);
