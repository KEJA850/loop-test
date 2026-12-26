import { beweis } from './gemein.mjs';
await beweis('„Gegen Unterzucker“ an, „normal“ von Hand gewählt, einmal „Mahlzeit“ und zurück: Es steht wieder „schnell“', `
leer();k("eintragen");k("art","Nur Essen");tipp("15");k("hypo");k("essen");k("tempo","normal");k("essenok");const vor=essText(S);k("art","Mahlzeit");k("art","Nur Essen");const nach=essText(S);
pruefe("Essen wirkt, vor und nach dem Umweg","normal, normal",vor+", "+nach,vor===nach&&S.hypo);k("fragen");pruefe("in der Datei","normal, gegen Unterzucker",D().eintraege[0].tempo+", "+D().eintraege[0].gegen_unterzucker,D().eintraege[0].tempo==="normal"&&D().eintraege[0].gegen_unterzucker);
leer();k("eintragen");k("art","Nur Essen");k("hypo");k("essen");k("favnehmen","1");const a1=essText(S);k("art","Mahlzeit");k("art","Nur Essen");pruefe("dasselbe mit dem Lieblingsessen Müsli, normal","normal, normal",a1+", "+essText(S),a1===essText(S));
leer();k("eintragen");k("art","Nur Essen");tipp("15");k("hypo");k("art","Mahlzeit");k("art","Nur Essen");pruefe("Gegenprobe ohne eigene Wahl","schnell bleibt",essText(S),essText(S)==="schnell");
`);
