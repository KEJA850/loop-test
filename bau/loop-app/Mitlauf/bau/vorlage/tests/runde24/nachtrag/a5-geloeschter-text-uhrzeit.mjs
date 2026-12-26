// Notiz geschrieben, Text wieder gelöscht: „Jetzt“ läuft wieder mit, und das muss auch dastehen, obwohl beim Tippen nichts neu gemalt wird. Sonst sieht sie 12:41, gespeichert wird 12:44 (Fund t6 Startzahl 79)
import { beweis } from './gemein.mjs';
await beweis('Uhrzeit nach gelöschtem Text', `
const ein=v=>{const e=T.querySelector("textarea");e.focus();e.value=v;e.dispatchEvent(new Event("input",{bubbles:true}));return e},zeile=()=>T.querySelector('.blatt [data-tu="zeit"][data-w="eintrag"] b,.blatt .liste .zeile b')?.innerText.replace(/\\s+/g," ");
JETZT=761;LAGE.value="normal";W=welt();S=start();zeichne();k("notiz");const e=ein("Kurve weg");const a=zeile();uhrGeht(764);zeichneBald();ein("");const b=zeile();const f=T.querySelector("textarea")===e&&document.activeElement===e;ein("Doch");uhrGeht(766);const c=zeile(),zeit=uhr(JETZT-S.vor);
pruefe("getippt um 12:41, um 12:44 alles gelöscht, wieder getippt","„Jetzt, 12:41“, dann „Jetzt, 12:44“, gespeichert würde 12:44. Das Textfeld bleibt dasselbe",[a,b,c,zeit,f].join(" | "),/12:41/.test(a)&&b==="Jetzt, 12:44"&&/12:44/.test(c)&&zeit==="12:44"&&f);
e.blur();ruheBis=0;zeichne();k("notizok");pruefe("gespeichert","12:44, wie es dastand",uhr(abs(W.notizen.at(-1))),uhr(abs(W.notizen.at(-1)))==="12:44");
JETZT=761;
`);
