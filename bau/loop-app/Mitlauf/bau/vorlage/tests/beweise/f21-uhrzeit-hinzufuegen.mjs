import { beweis } from './lauf.mjs';
await beweis('Nach der ersten zusätzlichen Uhrzeit fehlt der Knopf für die nächste', `
lage("normal");document.querySelector('#sprung [data-i="0"]').click();k("schritt");k("insulin","NovoRapid");k("schritt");k("wert","Basalrate");tipp("0,8");k("zeileneu");tipp("0,95");
pruefe("Basalrate mit drei Uhrzeiten eintragen, nach der zweiten Zeile","Knopf Uhrzeit hinzufügen ist da",[...T.querySelectorAll(".zeilenknoepfe button")].map(b=>b.innerText).join(" | "),!!q("zeileneu"));
k("feld","0");pruefe("Erst nach Antippen der ersten Zeile ab 00:00","(zum Vergleich)",[...T.querySelectorAll(".zeilenknoepfe button")].map(b=>b.innerText).join(" | "),true);`);
