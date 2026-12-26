import { beweis } from './lauf.mjs';
await beweis('Eintrag ändern: Uhrzeit bei „Nur Essen“ berichtigt, zurück auf „Mahlzeit“, die Uhrzeit springt still auf die alte', `
lage("normal");k("oeffne",1);k("aendern");k("art","Nur Essen");vor(150);const a=blattText().match(/Gegessen ([\\d:]+)/)[1];k("art","Mahlzeit");const b=blattText().match(/Abgegeben ([\\d:]+)/)[1];
pruefe("Mahlzeit 10:42, bei Nur Essen auf "+a+" gestellt, dann zurück auf Mahlzeit","10:12",b,b===a);`);
