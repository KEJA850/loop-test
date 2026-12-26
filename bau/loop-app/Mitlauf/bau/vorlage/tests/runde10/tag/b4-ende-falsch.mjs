import { beweis } from './lauf.mjs';
await beweis('Ende mit „Jetzt“ bestätigt, dann die Umstellung davor eintragen: gesperrt, ohne Ausweg oder mit falschem Rat', `
const weg=t=>/(lösch|Ende.*(stimmt|falsch|berichtig))/i.test(t);
lage("normal");pause(180);k("eintragen");k("art","Pumpe");k("pumpe","Weniger");tipp("0,4");k("feld","dauer");tipp("1");vor(20);k("fragen");const rat=glatt(S.frage.text);k("nein");k("abbrechen");k("ja");
wieder(0);const t=basal("Weniger","0,4","1",20);k("abbrechen");k("ja");
pruefe("Pause seit 09:41, Weniger seit 12:21. Die App rät: „"+(rat.match(/Dann zurück.*?eintragen\\./)||[""])[0]+"“ Sie tut es, die Zeit steht auf Jetzt","Weniger geht, oder die Meldung sagt, wie sie das Ende der Pause berichtigt",t,!/GESPERRT/.test(t)||weg(t));
lage("normal");basal("Weniger","0,4","4",120);wieder(0);const p=pause(20);k("abbrechen");k("ja");
pruefe("Weniger seit 10:41, Pumpe um 12:21 unterbrochen: zuerst „Vorzeitig beendet“ (Jetzt), dann Pausiert ab 12:21","ein Rat, der hilft",p,!/GESPERRT/.test(p)||(weg(p)&&!/Eine frühere Pause/.test(p)));
if(/Eine frühere Pause/.test(p)){const r=basal("Weniger","0","0,5",20);pruefe("sie folgt dem Rat: Weniger Basal, 0 IE/h, ab 12:21","geht",r,!/GESPERRT/.test(r));}`);
