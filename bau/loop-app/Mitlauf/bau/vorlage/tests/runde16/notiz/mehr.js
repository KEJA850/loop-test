const aus=[];const sag=(...a)=>aus.push(a.join(" "));
const fr=()=>S.frage?(S.frage.titel+" | "+S.frage.text.replace(/<br>/g," / ").replace(/<[^>]*>/g,"")):"(keine Frage)";
const bl=()=>(T.querySelector(".blatt")||T).innerText.replace(/\s+/g," ").replace("Testmodus, gibt kein Insulin ab ","");
// Uhrzeit stellen: absolut in Minuten des heutigen Tages (negativ = gestern), über die Knöpfe
const uhrStellen=(ziel)=>{let n=0;while(JETZT-S.vor!==ziel&&n++<400){const d=(JETZT-ziel)-S.vor;const s=Math.abs(d)>=60?60:5;k("vor",(d>0?"+":"-")+s);if(Math.abs((JETZT-ziel)-S.vor)<5&&JETZT-S.vor!==ziel){S.vor=JETZT-ziel;zeichne();break}}};
const um=(h,m=0)=>h*60+m;
const zeitSetzen=(ziel)=>{k("zeit","eintrag");uhrStellen(ziel);k("zeitok")};
const mahl=(g,d,t,o={})=>{S=start();zeichne();k("eintragen");if(o.kor)k("art","Korrektur");else{tipp(g)}k("feld","dosis");tipp(d);if(o.verz){k("verz");tipp(o.verz[0]);k("feld","std");tipp(o.verz[1])}if(t!=null)zeitSetzen(t);k("fragen");const f=fr();k("ja",o.pen?"pen":undefined);return f};
const pausiert=t=>{S=start();zeichne();k("eintragen");k("art","Pumpe");k("pumpe","Pausiert");if(t!=null)zeitSetzen(t);k("fragen");const f=fr();k("ja");return f};
const wieder=t=>{S=start();zeichne();k("laeuft");if(t!=null)uhrStellen(t);k("zeitok");const f=fr();k("ja");return f};
const weniger=(r,d,t,o={})=>{S=start();zeichne();k("eintragen");k("art","Pumpe");k("pumpe",o.mehr?"Mehr":"Weniger");if(o.prozent)k("prozent");k("feld","rate");tipp(r);k("feld","dauer");tipp(d);if(t!=null)zeitSetzen(t);if(q("fragen").disabled)return "GESPERRT: "+T.querySelector(".aktion").innerText;k("fragen");const f=fr();k("ja");return f};
const fertig=()=>{if(q("fertig"))k("fertig")};
const neuest=()=>[...W.eintraege].sort((a,b)=>b.id-a.id)[0];
const leer=()=>{lage("leer");W.lage="normal";zeichne()};
const oeffne=id=>{S=start();zeichne();k("tab","verlauf");k("oeffne",id)};
const D=()=>datenDatei();
// Ein Tag vergeht: alles rückt einen Tag nach hinten, die Uhr der Vorlage steht ja fest
const tagSpaeter=()=>{const v=m=>m==null||m===Infinity?m:m-1440;W.eintraege=W.eintraege.filter(e=>tagNr(abs(e))>tagNr(JETZT)-2).map(e=>({...e,zeit:e.zeit-1440,...("bis" in e?{bis:v(e.bis)}:{}),...(e.geplant!=null&&!Array.isArray(e.geplant)?{geplant:v(e.geplant)}:{}),...(e.eingabe!=null?{eingabe:v(e.eingabe)}:{}),...(e.berechnet!=null?{berechnet:v(e.berechnet)}:{}),...(e.loopZeit!=null?{loopZeit:v(e.loopZeit)}:{}),...(e.endeEingabe!=null?{endeEingabe:v(e.endeEingabe)}:{})}));S=start();zeichne()};

// Notizen
const schreib=t=>{const f=T.querySelector("textarea");f.value=t;f.dispatchEvent(new Event("input",{bubbles:true}))};
const zeitBei=(w,ziel)=>{k("zeit",w);uhrStellen(ziel);k("zeitok")};
const senden=()=>{S=start({ansicht:"daten",blatt:"teilen"});zeichne();k("gesendet","AirDrop");S=start({ansicht:"daten"});zeichne()};
const seitdem=()=>{S=start({ansicht:"daten"});zeichne();return txt().match(/Neu seitdem (.*?) Bitte/)[1]};
const notizListe=()=>{S=start({ansicht:"daten"});zeichne();return [...T.querySelectorAll("[data-tu=notizoeffne]")].map(b=>b.innerText.replace(/\s+/g," ").trim())};
