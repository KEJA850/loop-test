// Gegenprobe zu datenweg-1: Die Rückfrage rechnet nur vor. Tippt sie auf „Zurück“, darf danach nichts anders sein
import { beweis } from '../../beweise/lauf.mjs';
await beweis('Rückfrage zum Berichtigen, dann „Zurück“', `
lage('normal');const N='Kohlenhydrate zu Insulin',auf=(zahl,...tipps)=>{S=start({ansicht:'einstellungen',blatt:'werteblatt'});zeichne();k('wert',N);if(String(W.werte[N][0][1])!==zahl)tipp(zahl);k('zeit','wert');tipps.forEach(t=>k('vor',t));k('zeitok');k('wertspeichern');return S.frage.text.replace(/<[^>]*>/g,' ')},seit=(...a)=>{const f=auf(...a);k('ja');return f};
seit('7','+1440');const vorher=JSON.stringify([W.werteAlt[N],W.werte[N],datenDatei().werte]);auf('7');k('nein');
const nachher=JSON.stringify([W.werteAlt[N],W.werte[N],datenDatei().werte]);pruefe('nach „Zurück“','alles wie davor',nachher===vorher?'gleich':nachher,nachher===vorher);
seit('6','+1440','+1440');const f=seit('6');pruefe('danach 6 g vertippt und auf jetzt berichtigt: Was galt gestern um 20:00?','7, das war echt',wertUm(N,-240)+' | '+f,wertUm(N,-240)===7);
`);
