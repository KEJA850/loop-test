import { beweis } from '../tag/lauf.mjs';
await beweis('Basalraten an der Pumpe ablesen: Die App warnt vor „Bearbeiten“, denn dafür stoppt der DASH das Insulin (Handbuch Seite 87)', `
document.querySelector('#sprung [data-i="0"]').click();k("schritt");k("insulin","Lyumjev");k("schritt");
const gut=t=>/nur anschauen/i.test(t)&&/Bearbeiten/.test(t)&&/nicht von selbst/.test(t);
pruefe("Einrichtung, Schritt 3","nur anschauen, nicht „Bearbeiten“, startet nicht von selbst",blattText().slice(0,260),gut(blattText()));
k("wert","Basalrate");pruefe("Blatt Basalrate in der Einrichtung","dasselbe",blattText().slice(0,260),gut(blattText()));
lage("normal");k("tab","einstellungen");k("werteblatt");k("wert","Basalrate");const t=blattText();pruefe("Blatt Basalrate später, nach einer Änderung an der Pumpe","danach „Insulinabgabe fortsetzen“ tippen",t.slice(0,260),/Insulinabgabe fortsetzen/.test(t)&&/von selbst startet sie nicht/.test(t));
{const b=[...T.querySelectorAll(".blatt .rumpf b")].find(x=>/Insulinabgabe fortsetzen/.test(x.innerText)),r=T.querySelector(".rumpf").getBoundingClientRect(),q=b.getBoundingClientRect();pruefe("Der Hinweis ist beim Öffnen gleich zu sehen","im Bild",Math.round(q.top-r.top)+" Punkte unter dem oberen Rand",q.top>=r.top&&q.bottom<=r.bottom)}
k("blattzurueck");k("wert","Korrekturfaktor");pruefe("Gegenprobe: Korrekturfaktor","kein Hinweis",/Bearbeiten/.test(blattText())?"steht da":"steht nicht da",!/Bearbeiten/.test(blattText()));`);
