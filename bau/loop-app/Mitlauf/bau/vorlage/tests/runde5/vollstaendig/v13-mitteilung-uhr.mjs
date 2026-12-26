import { beweis } from './lauf.mjs';
await beweis('Seite Meldungen verspricht "Uhr am iPhone stimmt nicht: sofort", die Mitteilung gibt es nicht', `
lage("normal");k("tab","einstellungen");k("meldungen");pruefe("Versprochen","-",/Uhr am iPhone stimmt nicht sofort/.test(txt())?"Uhr am iPhone stimmt nicht, sofort":"nicht versprochen",true);
lage("uhr");S=start({ansicht:"sperre"});zeichne();pruefe("Sperrbildschirm bei falscher Uhr","Mitteilung mit: Deine Pumpe ist nicht betroffen",T.querySelector(".mitteilung")?.innerText||"keine",!!T.querySelector(".mitteilung"));`);
