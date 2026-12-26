import { beweis } from './lauf.mjs';
await beweis('Frühere Umstellung nachgetragen: Die Rückfrage sagt "Damit endet" über eine Pause, die gar nicht endet', `
const vor=m=>{k("zeit","eintrag");while(S.vor<m)k("vor",m-S.vor>=60?"+60":"+5");k("zeitok");};
lage("normal");k("eintragen");k("art","Pumpe");k("pumpe","Pausiert");vor(30);k("fragen");k("ja");
k("eintragen");k("art","Pumpe");k("pumpe","Weniger");tipp("0,4");k("feld","dauer");tipp("1");vor(240);k("fragen");const f=S.frage.text.replace(/<[^>]*>/g," ");k("ja");const l=laufend();
pruefe("Pause läuft seit 12:11, dazu vergessene Umstellung von 08:41 bis 09:41","kein 'Damit endet', denn danach steht auf Heute: "+(l?name(l)+", "+spanne(l):"nichts"),f,!(l&&/Damit endet/.test(f)));
lage("normal");k("eintragen");k("art","Pumpe");k("pumpe","Pausiert");vor(30);k("fragen");k("ja");k("eintragen");k("art","Pumpe");k("pumpe","Weniger");tipp("0,4");k("feld","dauer");tipp("1");k("fragen");pruefe("Gegenprobe: Umstellung ab jetzt löst die Pause ab","Damit endet steht da",/Damit endet/.test(S.frage.text)?"steht da":"fehlt",/Damit endet/.test(S.frage.text));`);
