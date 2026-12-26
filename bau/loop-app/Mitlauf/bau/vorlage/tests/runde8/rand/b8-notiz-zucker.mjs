import { beweis } from './lauf.mjs';
await beweis('Zucker an einer Notiz: Die Vorlage nimmt den nächstgelegenen Wert, der Plan (T26) den letzten davor, höchstens 15 Minuten alt', `
const probe=(l,vor)=>{lage(l);k("notiz");eing("notiztext","x");k("zeit","eintrag");for(let i=0;i<vor/5;i++)k("vor","+5");k("zeitok");k("notizok");
 const t=JETZT-vor,r=werteReihe().map((v,i)=>[JETZT-350+i*10,v]).filter(x=>x[0]<=t&&x[0]>=t-15).at(-1);
 const soll=r?(r[1]<=40?"TIEF":r[1]>=400?"HOCH":r[1])+" um diese Zeit":"kein Wert",ist=W.notizen.at(-1).zucker;
 const spaet=werteReihe()[Math.round((t-JETZT+350)/10)],zeitIst=JETZT-350+Math.round((t-JETZT+350)/10)*10;
 pruefe("Lage "+l+", aufgefallen um "+uhr(t),"nach T26: "+soll+(r?" (gemessen "+uhr(r[0])+")":""),ist+(spaet&&zeitIst>t?" (gemessen "+uhr(zeitIst)+", also danach)":""),ist===soll)};
probe("alt",10);probe("sinkt",5);probe("tief",25);`);
