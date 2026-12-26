// Zwei Daumen: Der zweite Finger liegt schon, bevor der erste loslässt. Hier kommt überhaupt kein Klick an (KEINKLICK), so streng wie es am iPhone höchstens sein kann. Jede Berührung zählt genau einmal, in der Reihenfolge des Aufsetzens
import { readFileSync } from 'node:fs'; import { fileURLToPath } from 'node:url'; import { join, dirname } from 'node:path'; import { mitFinger } from './beruehrung.mjs';
const hier = dirname(fileURLToPath(import.meta.url)); let rot = 0, gut = 0; const p = (was, soll, ist, ok) => { ok ? gut++ : rot++; console.log(`  ${ok ? 'ok    ' : 'FEHLER'} ${was}\n         erwartet:  ${soll}\n         geliefert: ${ist}`); };
console.log('Zwei Finger');
// Hebt Chrome wirklich nur den genannten Finger ab? Sonst prüfte alles hier zu wenig
const konsole = await mitFinger(async ({ js, send, mitte }) => {
  await js(readFileSync(join(hier, 'iphone.js'), 'utf8') + ';window.KLICK=(t,w)=>{sperrBis=0;[...T.querySelectorAll(\'[data-tu="\'+t+\'"]\')].filter(e=>!e.closest("[inert]")).find(e=>w===undefined||e.dataset.w===String(w)).click();sperrBis=0}');
  const auf = async (feld = 'dosis', klick = false) => { await js(`erledigt=[];LIEGEN.clear();DRUCK.length=LIEGT.length=VERLOREN.length=0;SPAET=false;KEINKLICK=${!klick};LAGE.value="normal";W=welt();S=start();zeichne();T.scrollIntoView();KLICK("eintragen");KLICK("feld","${feld}");sperrBis=0`); liegt.clear(); };
  // Finger mit eigener Nummer: `ab(1,'5')` setzt auf, `weg(1)` lässt los
  const liegt = new Map(), punkte = () => [...liegt].map(([id, q]) => ({ id, x: q.x, y: q.y }));
  const ab = async (id, w, tu = 'taste') => { liegt.set(id, await mitte(tu, w)); await send('Input.dispatchTouchEvent', { type: 'touchStart', touchPoints: punkte() }); };
  const zieh = async (id, x, y) => { const q = liegt.get(id); liegt.set(id, { x: q.x + x, y: q.y + y }); await send('Input.dispatchTouchEvent', { type: 'touchMove', touchPoints: punkte() }); };
  const weg = async id => { const q = liegt.get(id); liegt.delete(id); await send('Input.dispatchTouchEvent', { type: 'touchEnd', touchPoints: [{ id, x: q.x, y: q.y }] }); };      // genannt wird, wer loslässt
  const S = () => js('S.kh+"|"+S.dosis'), warte = ms => js(`await new Promise(r=>setTimeout(r,${ms}))`);
  const probe = async (was, soll, tu, klick, lies) => { await auf('dosis', klick); await tu(); await warte(20); const ist = lies ? await js(lies) : await S(); p(was, soll, ist, ist === soll); };
  await js('window.ENDEN=[];document.addEventListener("touchend",e=>ENDEN.push([...e.changedTouches].map(p=>p.identifier)+"/"+[...e.touches].map(p=>p.identifier)),{capture:true,passive:true})');
  await auf(); await ab(1, '1'); await ab(2, '2'); await weg(2); await weg(1); { const ist = await js('ENDEN.join(" ")'); p('Chrome hebt die Finger einzeln ab', '2/1 1/', ist, ist === '2/1 1/'); }
  await probe('„12“, der erste lässt zuerst los', '|12', async () => { await ab(1, '1'); await ab(2, '2'); await weg(1); await weg(2); });
  await probe('„12“, der zweite lässt zuerst los', '|12', async () => { await ab(1, '1'); await ab(2, '2'); await weg(2); await weg(1); });
  await probe('„4,5“ rollend', '|4,5', async () => { await ab(1, '4'); await ab(2, ','); await weg(1); await ab(3, '5'); await weg(2); await weg(3); });
  await probe('„55“ mit zwei Daumen auf derselben Taste', '|55', async () => { await ab(1, '5'); await ab(2, '5'); await weg(1); await weg(2); });
  await probe('drei Finger zugleich', '|1,5', async () => { await ab(1, '1'); await ab(2, ','); await ab(3, '5'); await weg(3); await weg(1); await weg(2); });
  await probe('„45“, dann die Löschtaste, überlappend', '|4', async () => { await ab(1, '4'); await ab(2, '5'); await weg(1); await ab(3, 'weg'); await weg(2); await weg(3); });
  await probe('Ziffer, der zweite Finger liegt schon auf „Kohlenhydrate“', '|7', async () => { await ab(1, '7'); await ab(2, 'kh', 'feld'); await weg(1); await weg(2); });
  // Was bestimmt, wohin die Ziffer geht, zählt in derselben Reihenfolge
  await probe('„Kohlenhydrate“ liegt noch, dann „45“', '45|', async () => { await ab(1, 'kh', 'feld'); await ab(2, '4'); await weg(1); await ab(3, '5'); await weg(2); await weg(3); });
  await probe('„45“, „Deine Dosis“ und „6“, alles überlappend', '45|6', async () => { await js('KLICK("feld","kh")'); await ab(1, '4'); await ab(2, '5'); await weg(1); await ab(3, 'dosis', 'feld'); await weg(2); await ab(4, '6'); await weg(3); await weg(4); });
  await probe('„Korrektur“ liegt noch, dann „3“', '|3', async () => { await js('KLICK("feld","kh")'); await ab(1, 'Korrektur', 'art'); await ab(2, '3'); await weg(1); await weg(2); });
  // „Pumpe“ hat noch keine Ziffern. Die 1 gibt es in dem Moment nicht, und sie darf nicht nach „Weniger“ doch noch auftauchen
  await probe('„Pumpe“, 1, „Weniger“, 0, alles überlappend', 'Weniger|0', async () => { await ab(1, 'Pumpe', 'art'); await ab(2, '1'); await weg(1); await ab(3, 'Weniger', 'pumpe'); await weg(3); await weg(2); await ab(4, '0'); await weg(4); }, false, 'S.pumpe+"|"+S.rate');
  // Rollen wählt kein Feld. Chrome bricht die Berührung beim Rollen ab, das iPhone nicht, darum rollt hier der Test selbst
  await js('document.head.append(Object.assign(document.createElement("style"),{textContent:"*{touch-action:none !important}"}))');
  await probe('auf „Kohlenhydrate“ gerollt, dann „7“', '|7', async () => { await ab(1, 'kh', 'feld'); await zieh(1, 0, -40); await js('T.querySelector(".rumpf").scrollTop+=40'); await weg(1); await ab(2, '7'); await weg(2); });
  await probe('noch beim Rollen setzt der zweite Finger auf „7“', '|7', async () => { await ab(1, 'kh', 'feld'); await zieh(1, 0, -40); await js('T.querySelector(".rumpf").scrollTop+=40'); await ab(2, '7'); await weg(2); await weg(1); });
  await probe('nur angehalten, was noch rollte, dann „7“', '|7', async () => { await js('T.style.height="520px";zeichne();const r=T.querySelector(".blatt.rollt,.rumpf");r.scrollTop=r.scrollTop>5?0:30;await new Promise(r=>requestAnimationFrame(()=>requestAnimationFrame(r)))'); await ab(1, 'kh', 'feld'); await weg(1); await ab(2, '7'); await weg(2); await js('T.style.height=""'); });
  await probe('Finger weggezogen', '|', async () => { await ab(1, '5'); await zieh(1, 0, -160); await weg(1); });
  await probe('auf die Nachbartaste gezogen', '|', async () => { await ab(1, '5'); await zieh(1, 110, 0); await weg(1); });
  await probe('weggezogen und wieder zurück auf dieselbe Taste', '|5', async () => { await ab(1, '5'); await zieh(1, 0, -160); await zieh(1, 0, 160); await weg(1); });
  await probe('einer weggezogen, während der andere tippt', '|2', async () => { await ab(1, '5'); await zieh(1, 0, -160); await ab(2, '2'); await weg(1); await weg(2); });
  await probe('abgebrochen (Anruf, Kontrollzentrum)', '|', async () => { await ab(1, '5'); liegt.clear(); await send('Input.dispatchTouchEvent', { type: 'touchCancel', touchPoints: [] }); });
  await probe('lange gehalten', '|5', async () => { await ab(1, '5'); await warte(1400); await weg(1); });
  // Mit Klick: Er kommt trotzdem noch hinterher, zählt aber nicht
  await probe('der Klick kommt doch noch, 5 und 100 ms danach', '|5', async () => { await ab(1, '5'); await weg(1); await warte(100); await js('T.querySelector(\'[data-tu="taste"][data-w="5"]\').click()'); }, true);
  await probe('danach zählt der nächste Tipp wieder', '|55', async () => { await ab(1, '5'); await weg(1); await js('T.querySelector(\'[data-tu="taste"][data-w="5"]\').click()'); await ab(1, '5'); await weg(1); }, true);
  // Bedienungshilfen schicken nur Klicks
  await probe('VoiceOver: nur Klicks, schnell hintereinander', '|55', async () => { await js('for(const w of ["5","5"])T.querySelector(\'[data-tu="taste"][data-w="\'+w+\'"]\').click()'); }, true);
  await probe('VoiceOver gleich nach einer Berührung auf einer anderen Taste', '|45', async () => { await ab(1, '4'); await weg(1); await js('T.querySelector(\'[data-tu="taste"][data-w="5"]\').click()'); }, true);
  // Kurz nach einem Bildschirmwechsel sind alle Knöpfe taub, auch die Tasten
  await probe('gleich nach dem Öffnen', '|', async () => { await js('sperrBis=performance.now()+400'); await ab(1, '5'); await weg(1); });
  // Zufall: Folgen aus 8 Tasten, bis zu drei Finger zugleich, dazwischen wird gezeichnet
  let saat = 7; const r = n => { saat = saat * 48271 % 2147483647; return saat % n; }; const falsch = []; let folgen = 0;
  for (let i = 0; i < 60; i++) { await auf('kh'); let soll = '', nr = 0; const da = [];
    for (let j = 0; j < 8;) { if (da.length && (da.length === 3 || r(2))) { await weg(da.splice(r(da.length), 1)[0]); continue; }
      const c = r(6) ? String(1 + r(9)) : 'weg'; soll = c === 'weg' ? soll.slice(0, -1) : soll.length < 3 ? soll + c : soll; j++; await ab(++nr, c); da.push(nr); if (!r(3)) await js(['JETZT++;zeichne()', 'zeichne()', 'sagen("Gespeichert.");zeichneBald()', 'S.meldung="";zeichneBald()'][r(4)]); }
    while (da.length) await weg(da.shift()); await warte(5); folgen++; const ist = (await S()).split('|')[0]; if (ist !== soll) falsch.push(`„${ist}“ statt „${soll}“`); }
  p(`Zufall: ${folgen} Folgen aus 8 Tasten, bis zu drei Finger zugleich`, 'immer genau, was sie getippt hat', falsch.slice(0, 6).join(' | ') || 'immer', !falsch.length);
});
for (const k of konsole) p('Konsole', 'nichts', k.slice(0, 300), false);
console.log(`${gut} bestanden, ${rot} Fehler`); process.exitCode = rot ? 1 : 0;
