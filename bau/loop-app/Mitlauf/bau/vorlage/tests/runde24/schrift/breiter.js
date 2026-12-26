// Macht die Schrift der App breiter, auf jedem Rechner gleich viel. Das iPhone hat eine andere Schrift als dieser PC, und auf GitHub ist es wieder eine andere
// Gemessen wird ein fester Satz. NORMALBREIT ist seine Breite am PC, wo die Vorlage entstanden ist, in Schriftgrößen je Zeichen. Was fehlt, kommt über den Abstand zwischen den Buchstaben dazu
// Eine wirklich breitere Schriftdatei ginge auch, aber die gibt es nicht überall. Ist die Schrift schon von sich aus so breit, bleibt sie, wie sie ist
const MUSTERSATZ="Korrekturbereich 100 bis 110 Sicherheitsgrenze 80 mg/dL Teil verzögert abgegeben Bolus vorzeitig abgebrochen",NORMALBREIT={klar:.4587,zitrone:.4549,tagebuch:.4894,kontrast:.4587};
const satzbreite=()=>{const s=document.createElement("span");s.textContent=MUSTERSATZ;s.style.cssText="position:absolute;white-space:nowrap;font-size:100px;font-weight:400";T.append(s);const b=s.getBoundingClientRect().width/100/MUSTERSATZ.length;s.remove();return b};
// Einmal: Jede Regel mit eigenem Abstand behält ihn und bekommt „--dazu“ obendrauf, alle anderen bekommen nur „--dazu“
{const geh=l=>{for(const r of l){const a=r.style?.letterSpacing;if(a)r.style.letterSpacing="calc("+(parseFloat(a)?a:"0em")+" + var(--dazu,0)*1em)";if(r.cssRules)geh(r.cssRules)}},b=[...document.styleSheets];b.forEach(x=>geh(x.cssRules));b[0].insertRule(":where(.telefon,.telefon *){letter-spacing:calc(var(--dazu,0)*1em)}",0)}
// Nach jedem Wechsel der Farben neu. Gibt zurück, wie viel breiter als am PC die Schrift jetzt ist
const breiter=faktor=>{const e=document.documentElement;e.style.setProperty("--dazu",0);e.style.setProperty("--dazu",Math.max(0,NORMALBREIT[A.design]*faktor-satzbreite()));return satzbreite()/NORMALBREIT[A.design]};
