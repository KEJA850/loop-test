// Prüft den gerade sichtbaren Zustand in T. Liefert Liste von Auffälligkeiten.
globalThis.pruefe=(knapp)=>{
 scrollTo(0,0);T.scrollTop=0;T.scrollLeft=0;const f=[],R=T.getBoundingClientRect(),sicht=e=>{const r=e.getBoundingClientRect();return r.width>0&&r.height>0};
 // oberste Ebene bestimmen: Rückfrage > Blatt/Teilen > Seite
 const ebene=T.querySelector(":scope > .frage")||T.querySelector(":scope > .blatt, :scope > .teilen")||T;
 const wurzel=ebene===T?[...T.children]:[ebene,...T.querySelectorAll(":scope > .fertig")];
 const txt=[];
 for(const w of wurzel){const tw=document.createTreeWalker(w,NodeFilter.SHOW_TEXT);let n;while(n=tw.nextNode()){if(!n.data.trim())continue;const e=n.parentElement;if(e.closest("svg")&&!e.closest("text"))continue;const cs=getComputedStyle(e);if(cs.visibility==="hidden")continue;const r=document.createRange();r.selectNodeContents(n);for(const c of r.getClientRects()){if(c.width<1)continue;txt.push({t:n.data.trim().slice(0,30),e,l:c.left,r:c.right,o:c.top,u:c.bottom})}}}
 // 1 abgeschnitten / aus dem Bild
 for(const x of txt){if(x.l<R.left-.5||x.r>R.right+.5)f.push("aus dem Telefon: "+x.t);for(let p=x.e;p&&p!==T;p=p.parentElement){const cs=getComputedStyle(p);if(p instanceof SVGElement&&p.tagName!=="svg")continue;if(cs.overflowX!=="visible"){const r=p.getBoundingClientRect();if(x.l<r.left-.5||x.r>r.right+.5)f.push("quer abgeschnitten: "+x.t+" um "+Math.max(r.left-x.l,x.r-r.right).toFixed(1));if(cs.overflowY==="hidden"&&(x.o<r.top-3||x.u>r.bottom+3))f.push("hoch abgeschnitten: "+x.t)}}}
 // 2 Text ragt aus eigenem Kasten (Knopf, Karte)
 for(const x of txt){const k=x.e.closest("button,.warn,.hinweis,.frage,.fertig,.aktiv div,.liste>*,.pumpenstand,.insel,.sperrkarte,.vergleich,.leer-karte,.hilfe,.test,.blattkopf");if(!k)continue;const r=k.getBoundingClientRect();if(x.l<r.left-.5||x.r>r.right+.5)f.push("ragt seitlich aus "+(k.className||k.tagName)+": "+x.t);if(x.o<r.top-2||x.u>r.bottom+2)f.push("ragt hoch aus "+(k.className||k.tagName)+": "+x.t)}
 // 3 Texte liegen aufeinander (gleicher Rollbereich)
 const box=e=>e.closest(".inhalt,.rumpf,.fuss,.frage,.aktion,.tasten,.blattkopf,.test,.status,.insel,.fertig")||T;
 for(let i=0;i<txt.length;i++)for(let j=i+1;j<txt.length;j++){const a=txt[i],b=txt[j];if(a.e===b.e&&a.t===b.t)continue;if(box(a.e)!==box(b.e))continue;const bx=Math.min(a.r,b.r)-Math.max(a.l,b.l),by=Math.min(a.u,b.u)-Math.max(a.o,b.o);const mh=Math.min(a.u-a.o,b.u-b.o);if(bx>1&&by>mh*.35)f.push("Text auf Text: "+a.t+" / "+b.t+" "+bx.toFixed(0)+"x"+by.toFixed(0))}
 // 4 Knopfhöhe
 for(const w of wurzel)for(const b of [...(w.matches("button")?[w]:[]),...w.querySelectorAll("button")]){if(b.classList.contains("strich")||!sicht(b))continue;const r=b.getBoundingClientRect(),h=b.offsetHeight;let hh=h;if(b.matches(".insel.an"))hh=h+14;if(hh<44)f.push("Knopf niedrig "+hh+": "+(b.innerText||b.getAttribute("aria-label")||"").slice(0,20).replace(/\n/g," "));if(b.offsetWidth<44)f.push("Knopf schmal "+b.offsetWidth+": "+b.innerText)}
 // 6 Rollen: kommt der letzte Inhalt über den Fuß?
 const inh=T.querySelector(".inhalt"),fu=T.querySelector(".fuss");if(ebene===T&&inh&&fu&&inh.lastElementChild){inh.scrollTop=1e5;const u=inh.lastElementChild.getBoundingClientRect().bottom,o=Math.min(...[...fu.children].map(e=>e.getBoundingClientRect().top));const uu=Math.min(u,inh.getBoundingClientRect().bottom+1e4);if(uu>o+1)f.push("letzter Inhalt unter Fuß um "+(uu-o).toFixed(0));if(inh.scrollWidth>inh.clientWidth+1)f.push("Inhalt rollt quer "+(inh.scrollWidth-inh.clientWidth))}
 const ru=T.querySelector(".rumpf");if(ru){if(ru.scrollWidth>ru.clientWidth+1)f.push("Rumpf rollt quer "+(ru.scrollWidth-ru.clientWidth))}
 // 7 Blatt/Rückfrage passt ins Telefon
 for(const e of T.querySelectorAll(":scope > .frage,:scope > .blatt,:scope > .teilen,:scope > .fertig,:scope .insel,:scope .sperrkarte,:scope .hilfe,:scope .symbole")){const r=e.getBoundingClientRect();if(r.top<R.top-.5||r.bottom>R.bottom+.5||r.left<R.left-.5||r.right>R.right+.5)f.push("Kasten aus dem Telefon: "+e.className)}
 // 8 Kästen außen übereinander
 const paar=(a,b)=>{const x=T.querySelector(a),y=T.querySelector(b);if(!x||!y)return;const p=x.getBoundingClientRect(),q=y.getBoundingClientRect();const h=Math.min(p.bottom,q.bottom)-Math.max(p.top,q.top),w=Math.min(p.right,q.right)-Math.max(p.left,q.left);if(h>1&&w>1)f.push("übereinander: "+a+" und "+b+" "+w.toFixed(0)+"x"+h.toFixed(0))};
 paar(".aussen .status span:first-child",".insel");paar(".aussen .status span:last-child",".insel");paar(".insel",".symbole");paar(".symbole",".hilfe");paar(".uhrzeit",".sperrkarte");paar(".sperrkarte",".sperrtaste");paar(".fertig",".fuss .haupt");paar(".fertig",".fuss .tabs");paar(".fertig",".aktion");paar(".hilfe",".strich");
 // 5 verdeckte Knöpfe
 for(const w of wurzel)for(const b of [...(w.matches("button")?[w]:[]),...w.querySelectorAll("button")]){if(b.classList.contains("strich")||!sicht(b)||b.closest("[inert]"))continue;const rb=b.closest(".rumpf,.inhalt");if(rb){const y=b.getBoundingClientRect(),z=rb.getBoundingClientRect();rb.scrollTop+=y.top+y.height/2-(z.top+z.height*.4)}const r=b.getBoundingClientRect();let g=0,n=0,wer="";for(const fx of [.15,.5,.85])for(const fy of [.25,.5,.75]){n++;const p=document.elementFromPoint(r.left+r.width*fx,r.top+r.height*fy);if(p&&(b===p||b.contains(p)))g++;else wer=p?(p.className||p.tagName):"nichts"}if(g<n)f.push("Knopf verdeckt "+(n-g)+"/"+n+" von "+wer+": "+(b.innerText||b.getAttribute("aria-label")||"").slice(0,24).replace(/\n/g," "))}
 return [...new Set(f)];
};1
