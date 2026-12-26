import { beweis } from './lauf.mjs';
await beweis('Einrichtung: Der abgehakte Punkt "Fokus erlauben" fehlt', `
const t=alleTexte(),wo=t.filter(x=>/Fokus|Nicht stören/i.test(x[1])).map(x=>x[0]);
lage("normal");S=start({blatt:"einrichten",schritt:4});zeichne();
pruefe("Schritt 4 der Einrichtung","Satz: Loop Test in jedem Fokus erlauben, auch Schlafen",[...T.querySelectorAll(".schritte li")].map(e=>e.innerText.trim().slice(0,45)).join(" | "),/Fokus|Nicht stören/i.test(txt()));
pruefe("Irgendwo in "+t.length+" Ansichten","mindestens einmal",wo.length+" mal",wo.length>0);`);
