// Steht auf dem Bildschirm genau das, was ein ganz neu gemaltes Bild zeigen würde? Gibt den ersten Unterschied zurück, sonst ""
// Übergangen wird nur, was die Seite nach dem Malen selbst einstellt: gesperrt hinter einem Blatt, rollendes Blatt, Text in einem Textfeld
const wieNeu=()=>{
 const ordne=(wurzel,echt)=>{const k=wurzel.cloneNode(true),felder=[...wurzel.querySelectorAll("textarea,input")];[...k.querySelectorAll("textarea,input")].forEach((f,i)=>{const v=felder[i].value;if(f.tagName==="TEXTAREA")f.textContent=v.trim().replace(/\u00a0/g," ");else f.setAttribute("value",v)});
  k.querySelectorAll("[inert]").forEach(e=>e.removeAttribute("inert"));k.querySelectorAll(".rollt").forEach(e=>e.classList.remove("rollt"));k.querySelectorAll(".blatt[style]").forEach(e=>e.removeAttribute("style"));if(SENDET?.lange)k.querySelectorAll("[data-tu]").forEach(e=>e.setAttribute("disabled",""));return k.innerHTML};
 const neu=document.createElement("div");neu.innerHTML=telefon(S);const a=ordne(T),b=ordne(neu);if(a===b)return"";let i=0;while(a[i]===b[i])i++;return"da: …"+a.slice(Math.max(0,i-60),i+90)+"… neu wäre: …"+b.slice(Math.max(0,i-60),i+90)+"…"};
