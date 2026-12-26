import { beweis } from '../tag/lauf.mjs';
// 18 Zeiten wie bei einem echten Profil, Raten erfunden. Gezählt wird jeder Tipper, gesperrt oder verdeckt zählt nicht
await beweis('18 Basalraten in der Einrichtung eintragen: ohne viel Tippen, ohne zu rollen, Summe stimmt', `
const zeiten=[0,1,3,4,5,6,7,8,9,10,11,12,14,15,17,18,20,22],raten=["0,70","0,75","0,80","0,85","0,90","1,00","1,05","0,95","0,60","0,65","0,70","0,80","0,75","0,90","1,10","0,85","0,80","0,75"];
let tipper=0,verdeckt=[];const sieht=b=>{const r=b.getBoundingClientRect(),h=document.elementFromPoint(r.left+r.width/2,r.top+r.height/2);return h===b||b.contains(h)};
const kk=(tu,w)=>{T.scrollIntoView({block:"start"});const b=[...T.querySelectorAll('.blatt [data-tu="'+tu+'"]')].find(e=>w===undefined||e.dataset.w===w);if(!b||b.disabled)throw Error("Knopf fehlt: "+tu+" "+w);if(!sieht(b))verdeckt.push(tu+" in Zeile "+S.zeilen.length);sperrBis=0;b.click();tipper++};
document.querySelector('#sprung [data-i="0"]').click();k("schritt");k("insulin","Lyumjev");k("schritt");k("wert","Basalrate");
zeiten.forEach((h,i)=>{if(i){kk("zeileneu");while(S.zeilen.at(-1)[0]<h*60)kk("ab","30");while(S.zeilen.at(-1)[0]>h*60)kk("ab","-30")}for(const c of raten[i])kk("taste",c)});
const nurZeit=tipper-raten.join("").length,summe=zeiten.reduce((m,h,i)=>m+parseFloat(raten[i].replace(",","."))*((zeiten[i+1]??24)-h),0);
pruefe("Tipper nur für Zeiten und Zeilen, dazu "+raten.join("").length+" für die Zahlen","höchstens 35",nurZeit,nurZeit<=35);
pruefe("Jeder Knopf ist ohne Rollen zu sehen","keiner verdeckt",verdeckt.slice(0,4).join(", ")||"keiner",!verdeckt.length);
pruefe("Summe zum Vergleichen mit der Pumpe",summe.toFixed(2)+" IE am Tag",(blattText().match(/Zusammen [^.]*\\./)||["fehlt"])[0],blattText().includes("Zusammen "+z(Math.round(summe*100)/100)+" IE am Tag"));
k("wertspeichern");const d=datenDatei().werte.find(w=>w.name==="Basalrate").zeilen;pruefe("In der Datei","18 Zeilen mit den richtigen Zeiten",d.length+": "+d.map(x=>x[0]).join(" "),JSON.stringify(d)===JSON.stringify(zeiten.map((h,i)=>[uhr(h*60),parseFloat(raten[i].replace(",","."))])));`);
