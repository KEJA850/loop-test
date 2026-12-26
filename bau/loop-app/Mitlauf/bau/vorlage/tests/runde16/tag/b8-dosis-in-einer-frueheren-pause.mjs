// Eine Dosis in einer Pause ist schon offen. Kommt danach eine zweite Pause, sagt niemand zusätzlich „War der Pod verstopft“, in keiner Reihenfolge
import { beweis } from './gemein.mjs';
await beweis('Dosis in einer Pause, danach eine zweite Pause', `
const pause=(a,b)=>{pausiert(a);wieder(b)},POD=/verstopft/;let f;
leer();mahl("45","4",um(11,1));fertig();const id=neuest().id;pause(um(10,31),um(11,31));f=pausiert(um(12,1));oeffne(id);pruefe("Dosis 11:01, Pause 10:31 bis 11:31, dann Pause ab 12:01","Frage und Eintrag ohne Satz zum Pod, im Eintrag „Noch offen“",f+" || "+bl().slice(0,500),!POD.test(f)&&!POD.test(bl())&&/Noch offen/.test(bl()));
leer();pause(um(10,31),um(11,31));pausiert(um(12,1));f=mahl("45","4",um(11,1));fertig();oeffne(neuest().id);pruefe("beide Pausen zuerst, dann die Dosis","dasselbe",f+" || "+bl().slice(0,500),!POD.test(f)&&/als pausiert drin/.test(f)&&!POD.test(bl())&&/Noch offen/.test(bl()));
`);
