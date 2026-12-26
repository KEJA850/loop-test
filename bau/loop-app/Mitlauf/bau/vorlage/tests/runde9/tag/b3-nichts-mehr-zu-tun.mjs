import { beweis } from './lauf.mjs';
await beweis('Zweiter verzögerter Bolus: Rückfrage verlangt noch einen Schritt, danach „nichts mehr zu tun“', `

lage("normal");verz("50","6","3","2",60);k("fertig");const f=glatt(verz("30","4","2","2",0)),b=blattText();
pruefe("Bildschirm nach der Rückfrage „Tipp danach in seinem Eintrag auf Vorzeitig abgebrochen“","nennt den offenen Abbruch von 11:41",b.slice(60),/Tipp danach/.test(f)&&!/nichts mehr zu tun/.test(b)&&/11:41/.test(b));
`);
