// Verzögerter Bolus 6 IE, 3 davon über 1 h, Beginn 11:41, um 12:21 abgebrochen. Danach die Uhrzeit der Dosis auf 10:41 berichtigt.
// Dann hätte der Bolus um 11:41 schon fertig sein müssen, der Abbruch um 12:21 ist unmöglich. Das Blatt „Vorzeitig abgebrochen“ lässt so eine Zeit nicht zu, „Eintrag ändern“ schon.
// node b8_abbruch_nach_dem_ende.mjs <vorlage.html>   Ausgang 1 = Fehler da
import { beweis } from '../../beweise/lauf.mjs';
await beweis('Beginn berichtigt, Abbruch liegt danach hinter dem geplanten Ende', `
  k("eintragen");k("feld","kh");tipp("60");k("feld","dosis");tipp("6");k("verz");k("feld","spaeter");tipp("3");k("feld","std");tipp("1");k("zeit","eintrag");k("vor","+60");k("zeitok");k("fragen");k("ja");
  const id=S.id;await w(500);k("fertig");k("oeffne",id);k("abbruch");k("feld","menge");tipp("5");k("zeit","abbruch");while(S.vor<20)k("vor","+5");k("zeitok");k("abbruchok");
  k("oeffne",id);k("abbruch");k("zeit","abbruch");const frueh=S.vmin,spaet=S.max;k("zeitzurueck");k("blattzurueck");if(S.blatt!=="eintrag"){S=start({blatt:"eintrag",id});zeichne()}
  k("aendern");k("zeit","eintrag");k("vor","+60");k("zeitok");
  const knopf=q("fragen"),frei=knopf&&!knopf.disabled,grund=T.querySelector(".aktion")?.innerText.replace(/\\s+/g," ");let text="";
  if(frei){k("fragen");text=S.frage.text.replace(/<[^>]+>/g," ");k("ja")}
  const e=datenDatei().eintraege.find(e=>e.id===String(id)),v=e.verzoegert;
  pruefe("Ändern sperrt oder weist hin","gesperrt oder ein Hinweis auf den Abbruch",frei?"nimmt es an, Rückfrage: "+text:"gesperrt: "+grund,!frei||/bbruch|bgebrochen/.test(text));
  pruefe("dauer_h in der Datei, oder sie weiß Bescheid","höchstens geplant.dauer_h = "+v.geplant?.dauer_h,"zeit "+e.zeit.slice(11,16)+", abgebrochen "+v.abgebrochen?.slice(11,16)+", dauer_h "+v.dauer_h,!v.geplant||v.dauer_h<=v.geplant.dauer_h||/bbruch|bgebrochen/.test(text));
`);
