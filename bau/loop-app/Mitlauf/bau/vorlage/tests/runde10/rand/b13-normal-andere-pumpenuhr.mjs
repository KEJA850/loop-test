// Pumpe zeigt eine andere Uhrzeit: „normal jetzt“, die Warnung „Stimmt das?“ und „gerade“ bei Deine Werte nehmen die Basalrate nach der iPhone-Uhr, die Pumpe folgt aber ihrer eigenen
import { beweis } from './lauf.mjs';
const planSagt = true;
await beweis('Auf Reisen: iPhone 12:41, Pumpe 05:41. Plan 0,80 ab 00:00 und 0,95 ab 06:00. An der Pumpe gelten gerade 0,80 IE/h', `
k("tab","einstellungen");k("pumpenuhrblatt");k("pumpenuhr","nein");for(let i=0;i<7;i++)k("vor","+60");k("zeitok");k("vor","0");k("zeitok");if(S.frage)k("ja");
k("werteblatt");const g=q("wert","Basalrate").innerText.replace(/\\s+/g," ");pruefe("Deine Werte, Basalrate „gerade“","0,80 IE/h",g,/0,80 IE/.test(g));k("blattzurueck");k("tab","heute");
k("eintragen");k("art","Pumpe");k("pumpe","Mehr");tipp("0,85");k("feld","dauer");tipp("1");const t=()=>T.querySelector(".blatt").innerText.replace(/\\s+/g," ");
pruefe("Feld „Neue Basalrate“","normal jetzt 0,80",t().match(/normal jetzt [\\d,]+/)[0],/normal jetzt 0,80/.test(t()));
pruefe("„Mehr“ mit 0,85, an der Pumpe wirklich mehr","keine Warnung",t().match(/0,85 ist nicht[^?]*\\?/)?.[0]||"keine",!/ist nicht mehr als normal/.test(t()));
k("pumpe","Weniger");tipp("0,85");pruefe("„Weniger“ mit 0,85, an der Pumpe mehr als normal","Warnung „Stimmt das?“",t().match(/0,85 ist nicht[^?]*\\?/)?.[0]||"keine Warnung",/ist nicht weniger als normal \\(0,80\\)/.test(t()));
pruefe("T14 sagt, nach welcher Uhr","nach der Uhr der Pumpe","${planSagt ? 'ja' : 'nur „zur Uhrzeit des Beginns“'}",${planSagt});
`);
