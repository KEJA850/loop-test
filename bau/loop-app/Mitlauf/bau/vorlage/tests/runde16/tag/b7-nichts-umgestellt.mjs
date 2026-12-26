// Neuer Stand mit einer Zeit, zu der er sowieso schon galt: An der Pumpe wurde da nichts umgestellt, also auch kein Rat dazu. Im Eintrag steht danach ebenfalls nichts Neues
import { beweis } from './gemein.mjs';
await beweis('Rat zum Umstellen nur, wo sich etwas ändert', `
const RAT=/das Insulin unterbrochen oder den Pod gewechselt|die Pumpe dafür umgestellt/,ein=()=>{S=start({ansicht:"einstellungen"});zeichne()};
const insulin=(n,t)=>{ein();k("insulinblatt");k("insulin",n);uhrStellen(t);k("zeitok");const f=fr();k("ja");return f},basal=(w,t)=>{ein();k("werteblatt");k("wert","Basalrate");k("feld","1");tipp(w);k("zeit","wert");uhrStellen(t);k("zeitok");k("wertspeichern");const f=fr();k("ja");return f};
for(const [n,neu,alt] of [["Insulin",t=>insulin("Fiasp",t),t=>insulin("NovoRapid",t)],["Basalrate",t=>basal("0,9",t),t=>basal("0,95",t)]]){
 lage("normal");leer();mahl("60","6",um(8,31),{verz:["3","4"]});fertig();const id=neuest().id;let f=neu(um(11,1));pruefe(n+" ab 11:01 geändert, der verzögerte Bolus von 08:31 läuft","mit Rat, und im Eintrag steht es",f,RAT.test(f)&&(oeffne(id),/Seit 11:01/.test(bl())));
 oeffne(id);const vorher=bl();f=alt(um(9,1));oeffne(id);pruefe(n+": der alte Stand ab 09:01, der galt da sowieso","kein Rat",f+" || "+bl().slice(0,300),!RAT.test(f))}
`);
