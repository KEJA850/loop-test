import { beweis } from './lauf.mjs';
await beweis('Frühere Pause als „Weniger Basal mit 0 IE/h“, so wie es die Meldung verlangt: Der Hinweis zum abgebrochenen verzögerten Bolus fehlt', `
lage("normal");verz("40","4","3","2",60);k("fertig");basal("Mehr","1,5","1",15);const g=pause(45);k("pumpe","Weniger");tipp("0");k("feld","dauer");tipp("0,5");k("fragen");const f=glatt(S.frage.text);
pruefe("Verzögerter Bolus 11:41 bis 13:41, Pause 11:56 bis 12:26 vergessen, Mehr ab 12:26 ist schon da. Meldung bei Pausiert: "+g,"Bei 0 IE/h ein Satz: War die Pumpe pausiert, ist auch der verzögerte Bolus abgebrochen",f,/verzögerte/.test(f));
lage("normal");verz("40","4","3","2",60);k("fertig");const h=glatt(pause(45));pruefe("Gegenprobe: dieselbe Pause als „Pausiert“","Hinweis",h,/verzögerter Bolus von 11:41 abgebrochen/.test(h));`);
