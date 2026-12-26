// Der Verlauf sagt „1 Eintrag wartet auf deine Bewertung“, zeigt aber bei keinem „Jetzt bewerten“
import { beweis } from './gemein.mjs';
await beweis('Verlauf: „wartet auf deine Bewertung“ und „Jetzt bewerten“ gehören zusammen', `
const V=()=>{S=start();zeichne();k("tab","verlauf");return txt().split("Verlauf Notiz")[1]},H=()=>{S=start();zeichne();return txt().split("Letzte Einträge")[1].split("Nur was du")[0]};
const zahlen=v=>{const m=v.match(/(\\d+) Eintr(ag|äge) warte/);return [m?+m[1]:0,(v.match(/Jetzt bewerten/g)||[]).length]};
// Dosis 12:31 mit der Pumpe, Pod-Ausfall ab 12:21 notiert, läuft wieder 12:41
leer();mahl("45","4",um(12,31));fertig();let v=V(),[a,b]=zahlen(v);pruefe("Vorher","Kopf und Liste gleich",a+" im Kopf, "+b+" in der Liste",a===b&&a===1);
pausiert(um(12,21));wieder(null);v=V();[a,b]=zahlen(v);pruefe("Danach steht die Dosis in der Pause","Kopf und Liste gleich",a+" im Kopf, "+b+" in der Liste | "+v,a===b);
const h=H();pruefe("Heute zeigt beides (Gegenprobe)","„Jetzt bewerten“ und „Dosis in der Pause klären“",h,/Jetzt bewerten/.test(h)&&/Dosis in der Pause klären/.test(h));
// schon bewertet: Die Bewertung ist im Verlauf auch weg
oeffne(W.eintraege.find(e=>e.du).id);k("note","passend");v=V();pruefe("Bewertet mit „passend“","steht im Verlauf wie bei jedem anderen Eintrag",v,/Loops Vorschlag: passend/.test(v));
`);
