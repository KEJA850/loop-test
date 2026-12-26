const TAGW=(t,w)=>t==="besonders"&&["Heute","Gestern","Vorgestern"].includes(w)?tagSchluessel(tagNr(JETZT)-["Heute","Gestern","Vorgestern"].indexOf(w)):w;      // „Besonderer Tag?“ trägt das Datum, die Prüfungen nennen den Tagesnamen
const q=(t,w)=>{w=TAGW(t,w);return [...T.querySelectorAll('[data-tu="'+t+'"]')].find(e=>w===undefined||e.dataset.w===String(w))};
// Abstand des iPhones zur Weltzeit: 60 im Winter, 120 im Sommer (ABSTAND=120 vor dem Aufruf). IPHPLUS macht aus einem Winterwert den passenden, ZONE steht am Ende jeder Zeit in der Datei
const IPH=abstandUm(JETZT),IPHPLUS=IPH-60,ZONE="+"+uhrzeit(IPH);
// klickt wie ein Mensch: nur sichtbare, freie Knöpfe. „In Prozent eingestellt“ ist von Anfang an ein, die Wege mit IE/h schalten es gleich aus (globalThis.MIT_PROZENT=1 lässt es an)
const k=(t,w)=>{sperrBis=0;const b=q(t,w);if(!b)throw Error("Weg stimmt nicht mehr, Knopf fehlt: "+t+" "+(w??"")+" bei "+schluessel()+" | "+T.innerText.replace(/\s+/g," ").slice(0,300));if(b.disabled||b.closest("[inert]"))throw Error("Weg stimmt nicht mehr, Knopf gesperrt: "+t+" "+(w??"")+" | "+T.innerText.replace(/\s+/g," ").slice(0,300));b.click();if(t==="pumpe"&&w!=="Pausiert"&&S.prozent&&!S.probeIE&&!globalThis.MIT_PROZENT){S.probeIE=1;sperrBis=0;q("prozent").click()}};
const txt=()=>T.innerText.replace(/\s+/g," "),tipp=s=>[...s].forEach(c=>k("taste",c)),w=ms=>new Promise(r=>setTimeout(r,ms));
const lage=l=>{LAGE.value=l;LAGE.dispatchEvent(new Event("change"))};
const dosis=(kh,d)=>{k("eintragen");tipp(kh);k("feld","dosis");tipp(d)};
const erg=[];const pruefe=(was,erwartet,geliefert,gut)=>erg.push({was,erwartet,geliefert:String(geliefert),gut:!!gut});
