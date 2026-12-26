import { beweis } from './lauf.mjs';
await beweis('Vergessene Dosis vom Vorabend aus Versehen mit „Jetzt“ gespeichert: Beim Ändern geht es nur 6 Stunden zurück', `
for(const art of ["Mahlzeit","Korrektur"]){lage("normal");k("eintragen");if(art==="Korrektur")k("art","Korrektur");else{tipp("45");k("feld","dosis")}tipp("4");k("zeit","eintrag");for(let i=0;i<17;i++)k("vor","+60");const neu=S.vor;k("zeitzurueck");
k("fragen");k("ja");k("fertig");k("oeffne",W.eintraege[0].id);k("aendern");k("zeit","eintrag");for(let i=0;i<17;i++)k("vor","+60");
pruefe(art+": beim Eintragen geht "+zeitVon(JETZT-neu)+". Gespeichert wurde 12:41, jetzt „Eintrag ändern“ und 17 Stunden zurück","gestern, 19:41 wie beim Eintragen",zeitVon(JETZT-S.vor)+" | "+blattText().slice(0,160),S.vor===17*60);}`);
