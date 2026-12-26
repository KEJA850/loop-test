import { beweis } from './lauf.mjs';
await beweis('Falscher Grund bleibt nach dem Ändern stehen', `
lage("normal");k("tab","verlauf");k("oeffne",5);k("aendern");k("verz");k("fragen");k("ja");k("oeffne",5);
pruefe('Schalter "Teil verzögert abgegeben" ausgeschaltet und gespeichert','Grund ohne "verzögert"',T.querySelector(".satz").innerText+" (gespeichert: verz="+eintrag(5).verz+", grund="+eintrag(5).grund+")",!/verzögert/.test(T.querySelector(".satz").innerText));`);
