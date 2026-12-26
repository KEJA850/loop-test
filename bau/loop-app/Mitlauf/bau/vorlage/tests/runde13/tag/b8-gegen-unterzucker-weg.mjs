import { beweis } from './gemein.mjs';
await beweis('„Gegen Unterzucker“ eingeschaltet, einmal „Mahlzeit“ angetippt und zurück: Schalter und „schnell“ sind still weg', `
leer();k("eintragen");k("art","Nur Essen");tipp("15");k("hypo");k("art","Mahlzeit");k("art","Nur Essen");const an=q("hypo").getAttribute("aria-checked");k("fragen");const e=neuest(),d=D().eintraege.find(x=>x.id===String(e.id));
pruefe("15 g gegen Unterzucker, Umweg über Mahlzeit","gegen_unterzucker true, tempo schnell","Schalter "+an+", Datei: gegen_unterzucker "+d.gegen_unterzucker+", tempo "+d.tempo,d.gegen_unterzucker&&d.tempo==="schnell");`);
