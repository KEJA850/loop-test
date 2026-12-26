// „Wann war es zu Ende?“: −1 Tag und +1 Tag nur, wenn der Beginn mehr als 24 Stunden her ist, nie über den Beginn oder jetzt hinaus
import { beweis } from './gemein.mjs';
await beweis('Ende nach mehreren Tagen', `
const auf=vor=>{lage("normal");W.umstaende=[{id:500,art:"krank",beginn:JETZT-vor,ende:null,eingabe:JETZT-vor,geloescht:null}];W.notizen=[{id:501,text:"",zeit:JETZT-vor,seite:"Heute",zucker:"kein Wert",neu:true,umstand:500}];notizAuf();k("zeit","notizende")};
const tage=()=>["+1440","-1440"].filter(w=>q("vor",w)).length,wo=()=>zeitVon(JETZT-S.vor);
auf(600);pruefe("Beginn vor 10 Stunden","keine Tagesknöpfe",tage(),tage()===0);auf(1440);pruefe("Beginn vor genau 24 Stunden","keine",tage(),tage()===0);auf(1500);pruefe("Beginn vor 25 Stunden","zwei, ohne „Testbeginn“",tage()+" "+/Testbeginn/.test(bl()),tage()===2&&!/Testbeginn/.test(bl()));
auf(3161);pruefe("Krank seit vorgestern 08:00","vorgeschlagen vorgestern 09:00",wo(),wo()==="vorgestern, 09:00");k("vor","-1440");const a=wo();for(let i=0;i<11;i++)k("vor","-60");const b=wo();k("vor","-1440");k("vor","-1440");const c=wo();for(let i=0;i<5;i++)k("vor","+1440");const d=wo();pruefe("+1 Tag, 11-mal +1 h, dann weiter in beide Richtungen","gestern 09:00, gestern 20:00, höchstens jetzt, frühestens 5 Minuten nach dem Beginn",[a,b,c,d].join(" | "),a==="gestern, 09:00"&&b==="gestern, 20:00"&&c==="12:41"&&d==="vorgestern, 08:05");
k("zeitok");k("notizok");pruefe("gespeichert","Ende steht in der Datei",JSON.stringify(datenDatei().umstaende),datenDatei().umstaende.length===1&&datenDatei().umstaende[0].ende==="2026-12-21T08:05:00"+ZONE);
`);
