// Zufallsprobe zu rand-2: „vorher X“ gegen die Datendatei. node zufall_vorher.mjs <vorlage.html>. Ausgang 1 = Zeile falsch
import { beweis } from '../../beweise/lauf.mjs';
await beweis('„Zuletzt geändert … vorher“ gegen die Datei', `
let x=99;const zufall=()=>{x^=x<<13;x>>>=0;x^=x>>>17;x^=x<<5;x>>>=0;return x/4294967296},w1=a=>a[Math.floor(zufall()*a.length)];
const N="Kohlenhydrate zu Insulin";const r={faelle:0,falsch:0,gleichWieJetzt:0,ohneZeile:0,ohneZeileTrotzAnders:0},bsp={};
for(let i=0;i<400;i++){lage("normal");const spur=[];for(let j=0;j<1+Math.floor(zufall()*3);j++){const g=w1(["8","9","10","12"]),seit=w1([0,0,60,1440,2880]);S=start({ansicht:"einstellungen",blatt:"werteblatt"});TU.wert(N);S.zeilen=S.zeilen.map(z=>[z[0],g]);S.zeilen=[S.zeilen[0]];S.seit=seit;TU.wertspeichern();if(S.frage)TU.ja();spur.push(g+" seit "+seit)}
 const l=datenDatei().werte.filter(q=>q.name===N),ab=Date.parse(l.at(-1).ab),v=[...l].reverse().find(q=>Date.parse(q.ab)<ab)?.zeilen[0][1],jetzt=l.at(-1).zeilen[0][1];
 S=start({ansicht:"einstellungen",blatt:"werteblatt"});TU.wert(N);zeichne();const t=T.querySelector(".blatt").innerText.replace(/\\s+/g," "),m=t.match(/Zuletzt geändert: .*?vorher ([\\d,]+)/);r.faelle++;
 if(!m){r.ohneZeile++;if(v!=null&&v!==jetzt&&l.length>1){r.ohneZeileTrotzAnders++;bsp.ohne=spur.join(" > ")}continue}
 const z1=+m[1].replace(",",".");if(z1!==v){r.falsch++;bsp.falsch??=spur.join(" > ")+" | Zeile "+z1+", Datei "+v}if(z1===jetzt){r.gleichWieJetzt++;bsp.gleich??=spur.join(" > ")+" | Zeile "+z1+", jetzt "+jetzt}}
pruefe("400 Folgen aus 1 bis 3 Änderungen","Zeile = Datei, nie gleich dem jetzigen Wert",JSON.stringify(r)+" "+JSON.stringify(bsp),!r.falsch&&!r.gleichWieJetzt&&!r.ohneZeileTrotzAnders);
`);
