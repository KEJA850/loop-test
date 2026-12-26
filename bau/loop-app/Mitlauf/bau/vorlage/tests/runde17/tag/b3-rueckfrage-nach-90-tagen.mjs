// 90 Tage mit 7 bis 8 Einträgen am Tag: Wie lange dauert es von „Dosis eintragen“ bis zur Rückfrage?
import { beweis } from './gemein.mjs';
await beweis('Dauer der Rückfrage am Ende des Tests', `
const fuelle=tage=>{leer();let id=1000;const E=[];
 for(let d=1;d<=tage;d++){const T0=-1440*d;for(const [m,g,du] of [[440,45,4],[735,60,5],[960,20,2],[1130,70,6.5],[1290,0,1]])E.push({id:++id,zeit:T0+m,typ:g?"Mahlzeit":"Korrektur",g:g||undefined,du,loop:du-.5,note:"passend",tempo:"normal",essvor:0});
  E.push({id:++id,zeit:T0+600,typ:"Nur Essen",g:15,hypo:true});E.push({id:++id,zeit:T0+1000,typ:"Pumpe",art:"Weniger",prozent:30,text:"30 % weniger",bis:T0+1090});
  if(d%2)E.push({id:++id,zeit:T0+1200,typ:"Mahlzeit",g:62,du:6,loop:null,grund:"verz",verz:true,spaeter:3,std:2})}
 W.eintraege=E.reverse();return E.length};
const miss=tage=>{const n=fuelle(tage),z=[];for(let i=0;i<2;i++){S=start({blatt:"eintragen",kh:"45",dosis:"4,0"});const t=performance.now();TU.fragen();z.push(performance.now()-t)}return [n,Math.min(...z)]};
const r=[3,30,60,90].map(t=>[t,...miss(t)]);
pruefe("4 IE und 45 g eintragen, dann „Dosis eintragen“","Die Rückfrage kommt sofort, auch am Tag 90 (hier: unter 1,5 Sekunden)",r.map(([t,n,ms])=>t+" Tage, "+n+" Einträge: "+Math.round(ms)+" ms").join(" | "),r.at(-1)[2]<1500);
`);
