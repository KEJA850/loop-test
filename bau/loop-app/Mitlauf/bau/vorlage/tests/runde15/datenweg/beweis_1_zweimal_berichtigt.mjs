// Zeit eines Werts zweimal berichtigt: Eine echte frühere Änderung geht verloren.
// node beweis_1_zweimal_berichtigt.mjs [vorlage.html]      Ausgang 1 = Fehler da
import { beweis } from '../../beweise/lauf.mjs';
await beweis('Beginn eines Werts zweimal berichtigt', `
  lage('normal'); S.ansicht='einstellungen'; zeichne();
  const N='Kohlenhydrate zu Insulin', seit=(zahl,...tipps)=>{ S=start({ansicht:'einstellungen',blatt:'werteblatt'}); zeichne(); k('wert',N); if(String(W.werte[N][0][1])!==zahl) tipp(zahl); k('zeit','wert'); tipps.forEach(t=>k('vor',t)); k('zeitok'); k('wertspeichern'); const f=S.frage.text.replace(/<[^>]*>/g,' '); k('ja'); return f; };
  const BEGINN=String(JETZT-TESTBEGINN);
  seit('8','+1440');                                   // richtig: seit gestern 12:41 gelten 8 g
  seit('7',BEGINN);                                    // heute neu: 7 g, aber aus Versehen „Testbeginn“
  seit('7','+1440','+1440','+1440');                   // berichtigt, immer noch zu früh: seit 3 Tagen
  const text=seit('7');                                // nochmal berichtigt, jetzt richtig: ab jetzt
  const um=t=>wertUm(N,t);
  pruefe('vorgestern (vor jeder Änderung)','10',um(-1500),um(-1500)===10);
  pruefe('gestern um 20:00, da galten die 8 g schon','8',um(-240),um(-240)===8);
  pruefe('heute um 08:00','8',um(480),um(480)===8);
  pruefe('jetzt','7',um(JETZT),um(JETZT)===7);
  pruefe('Rückfrage nennt die 8 g','Ab gestern, 12:41 gilt dann wieder: 8 g',text,/gestern, 12:41 gilt dann wieder: 8 g/.test(text));
  const st=datenDatei().werte.filter(w=>w.name===N).map(w=>w.ab.slice(5,16)+'='+w.zeilen[0][1]).join(', ');
  const gilt=t=>[...datenDatei().werte.filter(w=>w.name===N)].reverse().find(w=>w.ab<=iso(t)).zeilen[0][1];
  pruefe('In der Datendatei um 08:00, so liest es der PC','8',gilt(480)+'   ('+st+')',gilt(480)===8);
`);
