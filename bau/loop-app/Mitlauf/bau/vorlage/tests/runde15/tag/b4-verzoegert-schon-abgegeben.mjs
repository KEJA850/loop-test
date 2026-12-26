// Ein verzögerter Bolus, der gerade erst startet: Zwei Sätze der App behaupten, das ganze Insulin sei schon oder auf einmal abgegeben
import { beweis } from './gemein.mjs';
await beweis('Verzögerter Bolus gerade gestartet: Stimmen die Sätze?', `
leer();const f=mahl("45","6",null,{verz:["3","2"]});const e=neuest(),rest=Math.round(abs(e)+e.std*60-JETZT);
pruefe("Vorbedingung","3 IE laufen noch 120 Minuten",e.spaeter+" IE verteilt, noch "+rest+" Min.",e.spaeter===3&&rest===120);
pruefe("Überschrift der Frage","fragt nicht, ob 6 IE schon abgegeben sind, zum Beispiel „6,0 IE verzögert schon gestartet?“",f,!/6,0.IE schon abgegeben\\?/.test(f));
fertig();S=start();zeichne();k("wirkt");const w=bl(),z1=w.match(/Insulin auf einmal \\(Bolus\\) (\\d+,\\d)/);
pruefe("„Wirkt noch“, Zeile „Insulin auf einmal (Bolus)“","zählt nur, was auf einmal kam (3,0), oder heißt anders",z1?z1[0]+" IE":"heißt anders",!z1||z1[1]==="3,0");
S=start();zeichne();pruefe("Gegenprobe Heute","3,0 IE sofort, 3,0 IE verteilt",txt().split("Letzte Einträge")[1].slice(0,110),/3,0.IE sofort, 3,0.IE verteilt über 2.h/.test(txt()));
`);
