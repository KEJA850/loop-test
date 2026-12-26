// Ein Ende vor dem Beginn (oder keine 5 Minuten danach) darf nie auf „Speichern“ kommen: Der Kern lehnt es ab, und sie wüsste nicht, warum. node a1-ende-nie-vor-beginn.mjs [vorlage] [Startzahl] [Folgen]
import { beweis } from './gemein.mjs';
await beweis('Notiz: Ende nie vor dem Beginn', `
const s=saatkorn(${+process.argv[3] || 5}),wahl=l=>l[Math.floor(s()*l.length)],rot=[];let n={gespeichert:0,ende:0,schritte:0};
const NUR=["notizart","zeit","vor","zeitok","zeitzurueck","notizendeweg","notizok","arten","blattzurueck","nein","notizoeffne","abbrechen"];
for(let f=0;f<${+process.argv[4] || 450}&&!rot.length;f++){LAGE.value="normal";JETZT=761;W=welt();S=start({ansicht:"daten"});zeichne();k("notiz");const spur=[];
 for(let i=0;i<45&&!rot.length;i++){sperrBis=0;n.schritte++;
  if(s()<.2){const d=wahl([1,3,7,30,90,600,-20,-90]);spur.push("UHR"+d);uhrGeht(JETZT+d);zeichne();continue}
  if(!S.blatt){k("notiz");continue}
  const vorn=T.querySelector(".frage")||T.querySelector(".blatt");if(!vorn)break;
  const feld=vorn.querySelector("textarea");if(feld&&!T.querySelector(".frage")&&s()<.15){feld.value=wahl(["","Laufen","x"]);feld.dispatchEvent(new Event("input",{bubbles:true}));spur.push("Text:"+feld.value);continue}
  const l=[...vorn.querySelectorAll("[data-tu]")].filter(b=>!b.disabled&&(NUR.includes(b.dataset.tu)||b.dataset.tu==="ja"));if(!l.length)break;const vor_=l.filter(b=>b.dataset.w==="notizende"||b.dataset.tu==="zeitok"||b.dataset.tu==="vor"||/sport|krank/.test(b.dataset.w||""));const b=vor_.length&&s()<.6?wahl(vor_):wahl(l),tu=b.dataset.tu;spur.push(tu+(b.dataset.w?":"+b.dataset.w:""));
  if(tu==="notizok"){const beginn=JETZT-S.vor,ende=notizEnde(S);n.gespeichert++;if(ende!=null){n.ende++;if(ende-beginn<5||ende>JETZT&&!spur.some(x=>/UHR-/.test(x)))rot.push("Beginn "+uhr(beginn)+", Ende "+uhr(ende)+", jetzt "+uhr(JETZT)+": "+spur.slice(-9).join(" > "))}}
  b.click()}}
pruefe(JSON.stringify(n),"kein Ende vor dem Beginn, keines in der Zukunft",rot[0]||"keines",!rot.length&&n.ende>${(+process.argv[4] || 450) / 30});
// Kommt doch einmal eines herein, zum Beispiel aus einer Sicherung, ist „Speichern“ gesperrt
JETZT=761;W=welt();S=start({blatt:"notiz",seite:"Heute",notizart:"sport",vor:60,notizende:700});zeichne();pruefe("Beginn 11:41, Ende 11:40","gesperrt, es steht da, was fehlt",q("notizok").disabled+" "+bl().match(/Noch offen:.{0,40}/)?.[0],q("notizok").disabled&&/Noch offen: ein Ende nach dem Beginn/.test(bl()));
S=start({blatt:"notiz",seite:"Heute",notizart:"sport",vor:60,notizende:705});zeichne();const drei=q("notizok").disabled;S=start({blatt:"notiz",seite:"Heute",notizart:"sport",vor:60,notizende:706});zeichne();pruefe("4 und 5 Minuten nach dem Beginn","gesperrt, frei",drei+" "+q("notizok").disabled,drei&&!q("notizok").disabled);
k("zeit","notizende");k("vor","-5");k("zeitok");pruefe("Ende danach verstellt","frei",String(q("notizok").disabled),!q("notizok").disabled);
S=start({blatt:"notiz",seite:"Heute",notizart:"schwer",vor:60,notizende:600});zeichne();pruefe("„Hilfe gebraucht“ hat kein Ende","frei",String(q("notizok").disabled),!q("notizok").disabled);
// Der Knopf „Notiz mit Art“ neben dem Telefon passt zu jeder Uhrzeit
JETZT=761+3*1440;[...document.querySelectorAll("#sprung button")].find(b=>b.textContent==="Notiz mit Art").click();pruefe("„Notiz mit Art“ drei Tage später","Ende 75 Minuten nach dem Beginn",S.notizende-(JETZT-S.vor),S.notizende-(JETZT-S.vor)===75);JETZT=761;
`);
