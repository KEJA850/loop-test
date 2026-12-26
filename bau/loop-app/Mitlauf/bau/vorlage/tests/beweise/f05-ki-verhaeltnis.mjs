import { beweis } from './lauf.mjs';
await beweis('Werte, die am DASH erlaubt sind, lassen sich nicht eintragen', `
lage("normal");k("tab","einstellungen");k("werteblatt");k("wert","Kohlenhydrate zu Insulin");
pruefe("1 IE reicht für 7,5 g (DASH: 1 bis 150 g in Schritten von 0,1 g)","Komma-Taste vorhanden, 7,5 eintragbar",q("taste",",")?"Komma-Taste da":"keine Komma-Taste, nur ganze Gramm",!!q("taste",","));
k("blattzurueck");k("wert","Basalrate");k("feld","0");tipp("0");k("zeit","wert");k("zeitok");
pruefe("Basalrate 0 IE/h ab 00:00 (DASH: 0 bis maximale Basalrate)","Speichern möglich","Knopf gesperrt: "+q("wertspeichern").disabled+", "+(T.querySelector(".fehlt")?.innerText||""),!q("wertspeichern").disabled);`);
