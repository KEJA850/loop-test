import { beweis } from './gemein.mjs';
await beweis('Vorzeitig beendet: das geplante Ende steht schon da und wird als vorzeitiges Ende gespeichert, danach fehlt der Knopf', `
leer();weniger("0,4","2",um(9,0));const id=neuest().id;oeffne(id);k("laeuft",id);
if(q("zeitok").disabled){pruefe("Weniger 09:00 bis 11:00, um 12:41 „Vorzeitig beendet“, Zeit übersehen","„Übernehmen“ ist gesperrt",bl(),true);uhrStellen(um(10,30));k("zeitok");k("ja");pruefe("Gegenprobe 10:30","ende 10:30",D().pumpe[0].ende,D().pumpe[0].ende.includes("10:30"));return}
k("zeitok");const f=fr();if(S.frage)k("ja");oeffne(id);const knopf=!!q("laeuft",id);
pruefe("Weniger 09:00 bis 11:00, um 12:41 „Vorzeitig beendet“, Zeit übersehen","„Übernehmen“ ist gesperrt oder „Vorzeitig beendet“ bleibt da","Frage: "+f+" | Knopf danach da: "+knopf+" | ende_eingabe "+D().pumpe[0].ende_eingabe,knopf);`);
