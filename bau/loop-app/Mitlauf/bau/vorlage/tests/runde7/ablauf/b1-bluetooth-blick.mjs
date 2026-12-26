import { beweis } from './lauf.mjs';
await beweis('Bluetooth aus, Fingertest tief: Der Vergleich schickt sie zur Dexcom-App, die gerade keine Werte und keinen Alarm hat', `
for(const [wert,kh,d] of [["63","20","1,5"],["76","45","4"]]){
lage("bluetooth");const heute=txt();k("fingertest");tipp(wert);k("fingerok");dosis(kh,d);k("fragen");k("ja");await w(500);const v=blattText();
pruefe("Heute sagt: 'Auch die Dexcom-App bekommt keine Werte und gibt keinen Alarm'. Fingertest "+wert+", dann "+kh+" g und "+d+" IE","kein Rat, den Zucker in der Dexcom-App zu verfolgen",(v.match(/Der Zucker könnte.*?\\./)||[""])[0]+" "+(v.match(/Behalte.*?Blick\\./)||["(kein Rat)"])[0],/Auch die Dexcom-App bekommt keine Werte/.test(heute)&&!/Dexcom-App im Blick/.test(v));}
lage("tief");dosis("20","1,5");k("fragen");k("ja");await w(500);pruefe("Gegenprobe: Bluetooth an, Sensor TIEF","Rat zur Dexcom-App darf stehen",/Dexcom-App/.test(blattText())?"steht da":"fehlt",/Dexcom-App/.test(blattText()));`);
