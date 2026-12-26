// Aus Fassung 3 des Vertrags: Stunden an der Kurve haben immer die jetzige Zeitzone (4.3), Sekunden gehen mit dem Getippten (6.1), Pumpe und iPhone ohne ganze Tage (2.5), „Ja, dieselbe“ fragt nicht, wenn die Pumpe schon passt (3.6)
import { beweis } from './gemein.mjs';
await beweis('Vier Punkte aus Fassung 3', `
const F=a=>[{ab:-Infinity,abstand:a}],ORT=(z,a)=>({zone:z,abstaende:F(a)}),ZH=ORT("Zürich",60),LO=ORT("London",0),NY=ORT("New York",-300);
const da=(jetzt,zonen)=>{NULLPUNKT=Date.UTC(2027,1,12)/60000;JETZT=jetzt;TESTBEGINN=-20*1440;FEST.clear();ZONEN=zonen;LAGE.value="normal";W=welt();leer();W.umstaende=[];W.notizen=[];S=start();zeichne()};
const lande=(z,min)=>{uhrGeht(JETZT+min);zoneNeu([z,...ZONEN.filter(x=>x!==z)]);zeichne()},stunden=()=>[...T.querySelectorAll(".kurve svg text")].map(t=>t.textContent).filter(t=>/\\d\\sUhr$/.test(t)).join(" ");
const drin=(id,t,ab)=>{W.eintraege.unshift({id,zeit:t,eingabe:t,tempo:"normal",note:null,loop:null,grund:"unklar",typ:"Mahlzeit",g:45,du:4,essvor:0});nr=Math.max(nr,id+1);FEST.set(t,ab)};
const heuteIst=()=>datumLang(typeof tagHeute==="function"?tagHeute():tagNr(JETZT));
// 1 Kurve: Einträge und Getipptes in derselben Minute wie eine Stunde darunter
da(13*60+41,[LO,ZH]);const rein=stunden();for(let m=JETZT-360;m<JETZT;m++)if((m%60)===0)drin(800+m,m,60);zeichne();pruefe("Einträge aus Zürich genau zur vollen Stunde, jetzt in London","dieselben Stunden wie ohne Einträge: "+rein,stunden(),stunden()===rein&&/12\\sUhr/.test(rein));
da(12*60,[ZH]);k("eintragen");tipp("45");lande(NY,341);const mit=stunden();k("abbrechen");k("ja");pruefe("um 13:00 in Zürich getippt, nach der Landung","Stunden wie ohne Blatt",mit+" | "+stunden(),mit===stunden()&&mit.length>5);
da(12*60,[ZH]);k("eintragen");tipp("45");lande(NY,341);k("zeit","eintrag");k("vor","-5");k("vor","-5");k("zeitok");const ge=Object.keys(S.fest||{}).map(Number).sort((a,b)=>a-b),soll=[JETZT-S.vor];pruefe("zweimal verstellt und übernommen","gemerkt ist nur der Abstand der Zeit, die dasteht",ge.join()+" | "+soll,ge.join()===soll.join());
da(12*60,[ZH]);k("eintragen");tipp("45");lande(NY,341);k("taste","weg");k("taste","weg");pruefe("nach der Landung alles gelöscht","„Jetzt“ in New York, nichts gemerkt",JSON.stringify(S.fest||{})+" "+bl().match(/(Abgegeben|Gegessen|Uhrzeit).{0,16}/)?.[0],!Object.keys(S.fest||{}).length);
// Jetzt ist heute, auch wenn sie in dieser Minute in einer anderen Zeitzone getippt hat
da(23*60+30,[ZH]);k("eintragen");tipp("45");zoneNeu([NY,ZH]);zeichne();pruefe("in derselben Minute springt das iPhone von 00:30 auf 18:30 am Vortag","heute ist der 12. Februar",heuteIst(),heuteIst()==="12. Februar");
// 2 Sekunden
da(761,[ZH]);let sek=.55;GENAU=()=>JETZT+sek;k("eintragen");tipp("4");const u1=S.um;k("taste","weg");const u2=S.um;sek=.9;tipp("5");const u3=S.um;pruefe("4 getippt, gelöscht, 5 getippt","Sekunden vom ersten, keine, Sekunden vom letzten Tipp",[u1,u2,u3].join(" | "),u1===761.55&&u2==null&&u3===761.9);
k("art","Pumpe");const p0=S.umPumpe;k("pumpe","Pausiert");const p1=S.umPumpe,p3=S.um;pruefe("danach oben auf „Pumpe“ und eine Umstellung gewählt","erst mit der Wahl eigene Sekunden, die der Mahlzeit bleiben",[p0,p1,p3].join(" | "),p0==null&&p1===761.9&&p3===761.9);
da(761,[ZH]);k("notiz");const ta=T.querySelector("textarea");ta.value="x";ta.dispatchEvent(new Event("input",{bubbles:true}));const n1=S.um;ta.value="";ta.dispatchEvent(new Event("input",{bubbles:true}));const n2=S.um;pruefe("Notiz: ein Buchstabe, wieder gelöscht","Sekunden, dann keine",n1+" | "+n2,n1===761.9&&n2==null);
// Eine neu gewählte Uhrzeit hat nicht mehr die Sekunden vom ersten Tipp. „Jetzt“ sind die Sekunden von jetzt, jede andere ist die volle Minute
da(761,[ZH]);sek=.55;k("eintragen");tipp("4");uhrGeht(770);sek=.25;zeichne();k("zeit","eintrag");k("vor","0");k("zeitok");pruefe("um 12:41:33 getippt, um 12:50:15 „Jetzt“ gewählt","12:50 mit 15 Sekunden",genau(JETZT-S.vor),genau(JETZT-S.vor)===770.25);
da(761,[ZH]);sek=.55;k("eintragen");tipp("4");k("zeit","eintrag");k("vor","+5");k("vor","-5");k("zeitok");pruefe("5 Minuten zurück und wieder vor","die Sekunden vom ersten Tipp",genau(JETZT-S.vor),genau(JETZT-S.vor)===761.55);
GENAU=()=>JETZT;
// 3 Ohne ganze Tage
const uhren=(iphone,pumpe)=>{da(761,[ORT("x",iphone)]);W.pumpenuhr={gleich:false,seit:null,abstand:pumpe}};
uhren(780,1495);pruefe("iPhone in Neuseeland (780), Pumpe 1495","11 Stunden 55 Minuten mehr",uhrDiff(JETZT),/zeigt 11 Stunden 55 Minuten mehr/.test(uhrDiff(JETZT))&&pumpeGleich()===false);
uhren(-660,780);pruefe("iPhone −660, Pumpe 780, genau ein Tag auseinander","dieselbe Uhrzeit",JSON.stringify([uhrDiff(JETZT),pumpeGleich()]),uhrDiff(JETZT)===""&&pumpeGleich()===true);
uhren(-660,775);pruefe("iPhone −660, Pumpe 775","kein Satz unter 15 Minuten, aber nicht dieselbe",JSON.stringify([uhrDiff(JETZT),pumpeGleich()]),uhrDiff(JETZT)===""&&pumpeGleich()===false);
uhren(-660,720);S=start({ansicht:"einstellungen"});zeichne();k("pumpenuhrblatt");k("pumpenuhr","nein");const pw=[S.vor,T.querySelector(".zeitwahl b").innerText.replace(/\\s+/g," ")].join(" ");pruefe("dieselbe Uhr verstellen, iPhone −660, Pumpe 720","60 Minuten weniger als das iPhone, die Tasten gehen",pw,S.vor===60);k("vor","-5");pruefe("5 Minuten später","55",String(S.vor),S.vor===55);
// 4 „Ja, dieselbe“
da(761,[ZH]);LAGE.value="sommer";W=welt({lage:"sommer"});W.pumpenuhr={gleich:true,seit:null,abstand:60};S=start();zeichne();k("pumpenuhr","ja");pruefe("Hinweis „Neue Uhrzeit am iPhone“, die Pumpe zeigt schon dasselbe","„Notiert.“, kein Blatt, kein neuer Stand, Hinweis weg",JSON.stringify([S.blatt,S.meldung,W.uhrAlt.length,/Neue Uhrzeit/.test(T.innerText)]),S.blatt===null&&S.meldung==="Notiert."&&W.uhrAlt.length===0&&!/Neue Uhrzeit/.test(T.innerText));
LAGE.value="sommer";W=welt({lage:"sommer"});W.pumpenuhr={gleich:true,seit:null,abstand:0};S=start();zeichne();k("pumpenuhr","ja");pruefe("dasselbe, die Pumpe war 1 Stunde daneben","fragt, seit wann",S.blatt+" "+S.ziel,S.blatt==="zeit"&&S.ziel==="uhr");
S=start({ansicht:"einstellungen"});LAGE.value="normal";W=welt();zeichne();k("pumpenuhrblatt");k("pumpenuhr","ja");pruefe("aus den Einstellungen „Ja, dieselbe“","fragt wie bisher",S.blatt+" "+S.ziel,S.blatt==="zeit"&&S.ziel==="uhr");
FEST.clear();stelleAbstand(IPH);JETZT=761;TESTBEGINN=-5760;
`);
