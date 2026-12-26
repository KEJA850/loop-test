// Was ein Durchgang sich merkt, darf keinen Buchstaben ändern: Jede Anzeige und jede Rückfrage einmal mit Merken und einmal ohne. Und danach ist alles vergessen
// node a3-merken-aendert-keinen-text.mjs [vorlage.html] [Startzahl] [Lagen]
import { beweis } from './gemein.mjs';
const SAAT = +(process.argv[3] || 17), LAGEN = +(process.argv[4] || 700);
await beweis('Merken ändert keinen Text', `
const z=saatkorn(${SAAT}),n={Lagen:0,Texte:0,Sätze:0,Bildschirme:0},anders={};const merke=(w,a,b)=>{let i=0;while(a[i]===b[i])i++;anders[w]??="mit „"+a.slice(Math.max(0,i-80),i+160)+"“, ohne „"+b.slice(Math.max(0,i-80),i+160)+"“"};
const ohne=()=>JSON.stringify(W.eintraege.map(e=>[e.id,lesbar(e)])),mit=()=>JSON.stringify([...eintragsTexte()].map(([id,x])=>[id,x.saetze]));
for(let i=0;i<${LAGEN};i++){zufallsWelt(z);n.Lagen++;const a=mit(),b=ohne();n["Sätze"]+=(b.match(/ipp /g)||[]).length;n.Texte++;if(a!==b)merke("Einträge",a,b);
 for(const s of [{},{ansicht:"verlauf"},{ansicht:"daten"},...W.eintraege.slice(0,3).map(e=>({blatt:"eintrag",id:e.id})),{blatt:"eintragen",art:"Pumpe",pumpe:"Weniger",rate:"30",prozent:true,dauer:"1",vor:60}]){const x=telefon(start(s)),roh=bildTeileRoh(start(s)),y=TEILE.map(n=>roh[n]||"").join("");n.Bildschirme++;if(x!==y)merke("Bildschirm "+JSON.stringify(s),x,y)}
 S=start({blatt:"eintragen",kh:"45",dosis:"4",vor:Math.floor(z()*200),max:1440});const p=JSON.stringify(durchgang(()=>rueckfrage(S))),q=JSON.stringify(rueckfrage(S));n.Texte++;if(p!==q)merke("Rückfrage",p,q);
 if(MERK!==null)merke("danach nicht vergessen","","x")}
pruefe(JSON.stringify(n),"kein Unterschied",JSON.stringify(anders)==="{}"?"keiner":JSON.stringify(anders).slice(0,1500),JSON.stringify(anders)==="{}"&&n["Sätze"]>n.Lagen);
// Ändert sich danach etwas, wird neu gerechnet
leer();mahl("60","6",um(11,1),{verz:["3","2"]});fertig();const id=neuest().id;eintragsTexte();const v1=JSON.stringify(eintragsTexte().get(id).saetze);pausiert(um(11,31));const v2=JSON.stringify(eintragsTexte().get(id).saetze);pruefe("Pause danach eingetragen","der Eintrag weiß es sofort",v1+" > "+v2,v1!==v2&&/Pause/.test(v2));
`);
