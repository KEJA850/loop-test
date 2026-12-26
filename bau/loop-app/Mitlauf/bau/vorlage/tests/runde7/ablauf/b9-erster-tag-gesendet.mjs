import { beweis } from './lauf.mjs';
await beweis('Erster Tag: Nach dem ersten Senden springt Daten auf 5 Tage und 1.390 Zuckerwerte', `
const d=()=>{const t=txt();return (t.match(/Zuletzt gesendet (.*?) Neu seitdem/)||[])[1]+", "+(t.match(/Zeitraum (.*?) Zuckerwerte/)||[])[1]+", "+(t.match(/Zuckerwerte (\\S+)/)||[])[1]+" Zuckerwerte"};
lage("leer");k("tab","daten");const a=d();k("vorbereiten");await w(1250);const b=T.querySelector(".teilen").innerText.replace(/\\s+/g," ").slice(0,60);k("gesendet","AirDrop");const c=d();
pruefe("Erster Tag, vor dem Senden: "+a,"beim Teilen 1 Tag",b,!/5 Tage/.test(b));pruefe("Gleich nach dem Senden","1 Tag und 36 Zuckerwerte",c,/1 Tag/.test(c));
const i=SPRUNG.findIndex(x=>x[0]==="Erster Start");document.querySelector('#sprung [data-i="'+i+'"]').click();S=start({});zeichne();k("tab","daten");const e=d();pruefe("Frisch über 'Erster Start' eingerichtet, nie gesendet","noch nie, 1 Tag",e,/noch nie/.test(e));`);
