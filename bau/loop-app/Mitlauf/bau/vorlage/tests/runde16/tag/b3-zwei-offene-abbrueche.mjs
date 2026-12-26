// Zwei verzögerte Boli ohne eingetragenen Abbruch: Die nächste Dosis nennt nur einen, und welcher das ist, hängt davon ab, was sie zuerst eingetippt hat
import { beweis } from './gemein.mjs';
await beweis('Zwei offene Abbrüche, nur einer wird genannt', `
const V=t=>{mahl("60","6",t,{verz:["3","4"]});fertig()},erg2=[];
for(const [n,reihe] of [["08:01 zuerst",[um(8,1),um(10,1)]],["10:01 zuerst",[um(10,1),um(8,1)]]]){leer();reihe.forEach(V);pausiert(um(11,31));wieder(um(11,41));const offen=W.eintraege.filter(e=>offenerAbbruch(e)).length,f=mahl("45","4",null);fertig();oeffne(nr);const e=bl(),nenntF=["08:01","10:01"].filter(z=>f.includes(z)),nenntE=["08:01","10:01"].filter(z=>e.includes(z));erg2.push(nenntE.join());
 pruefe("Eingetippt: "+n+", dann Pause 11:31 bis 11:41, dann Mahlzeit 12:41","beide offenen Boli stehen in der Rückfrage und im Eintrag",offen+" offen, Rückfrage nennt "+nenntF.join(" und ")+", Eintrag nennt "+nenntE.join(" und "),nenntF.length===2&&nenntE.length===2)}
pruefe("Beide Reihenfolgen","im Eintrag steht dasselbe",erg2.join(" gegen "),erg2[0]===erg2[1]);
`);
