// So zählt ein iPhone einen Tipp, nachgestellt in Chrome: Der Klick kommt nur an, wenn unter dem Finger noch genau der Knopf liegt, auf den er aufgesetzt hat. Chrome gibt ihn sonst einfach dem neuen Knopf
// SPAET=true: Klicks bleiben liegen, bis `liefere()` den ältesten zustellt. So kommt der Klick des ersten Tipps erst, wenn der Finger schon wieder liegt
// KEINKLICK=true: Es kommt überhaupt kein Klick an, wie vielleicht bei zwei Fingern zugleich
window.DRUCK=[];window.LIEGT=[];window.SPAET=false;window.KEINKLICK=false;window.VERLOREN=[];
{const knopf=e=>e?.closest?.("[data-tu]"),name=b=>b.dataset.tu+(b.dataset.w?":"+b.dataset.w:"");
 const stelleZu=k=>{const da=knopf(document.elementFromPoint(k.x,k.y));if(!k.b.isConnected||da!==k.b){VERLOREN.push(name(k.b));return}k.b.click()};
 window.addEventListener("touchstart",e=>{for(const p of e.changedTouches)DRUCK.push({id:p.identifier,b:knopf(p.target),x:p.clientX,y:p.clientY})},{capture:true,passive:true});
 // Hat die Seite die Berührung selbst genommen, kommt kein Klick mehr
 window.addEventListener("touchend",e=>{if(e.defaultPrevented)for(const p of e.changedTouches)DRUCK.splice(DRUCK.findIndex(k=>k.id===p.identifier),1)},{passive:true});
 window.addEventListener("click",e=>{if(!e.isTrusted)return;e.stopImmediatePropagation();e.preventDefault();const k=DRUCK.shift();if(!k?.b||KEINKLICK)return;SPAET?LIEGT.push(k):stelleZu(k)},true);
 window.liefere=()=>{const k=LIEGT.shift();if(k)stelleZu(k);return !!k}}
