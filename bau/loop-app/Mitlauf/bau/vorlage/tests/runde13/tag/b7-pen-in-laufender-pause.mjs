import { beweis } from './gemein.mjs';
await beweis('Pod defekt, Pen benutzt, aus Versehen „Ja, mit der Pumpe“: „Noch offen“ schickt nur zu „Läuft wieder“', `
leer();pausiert(um(11,0));mahl("","2",um(12,20),{kor:1});const t=bl();
pruefe("Pause läuft wirklich noch, Pendosis 12:20 als Pumpe gespeichert","Der Satz nennt auch den Pen, wie bei der beendeten Pause",t,/Pen/.test(t));
fertig();S=start();zeichne();k("laeuft");k("zeitok");
pruefe("Wer dem Rat folgt","Die Frage lässt den Pen-Fall offen",fr(),!/Da lief sie schon wieder/.test(fr())||/Pen/.test(fr()));`);
