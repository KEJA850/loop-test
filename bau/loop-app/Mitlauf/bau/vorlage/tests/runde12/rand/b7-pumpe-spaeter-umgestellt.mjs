// Morgen der Zeitumstellung: iPhone springt, die Pumpe steht noch auf der alten Zeit. Sie antwortet richtig „Nein, eine andere“.
// Stellt sie die Pumpe am Nachmittag um, muss sie das eintragen. Sagt ihr das jemand? Ausgang 1 = nein
import { beweis } from './lauf.mjs';
await beweis('Pumpe erst nach der Antwort umgestellt', `
lage('sommer');pruefe('Hinweis steht da','Neue Uhrzeit am iPhone',txt().match(/Neue Uhrzeit.{0,120}/)?.[0],/Neue Uhrzeit/.test(txt()));
k('pumpenuhr','nein');pruefe('Pumpe steht auf der alten Zeit','11:41',txt().match(/Wie spät.{0,80}/)?.[0],/11:41/.test(txt()));k('zeitok');
const direkt=txt(),m=T.querySelector('.frage')?.innerText;
pruefe('Meldung danach','nennt, dass sie ein späteres Umstellen eintragen muss, und wo',m,/später um/.test(m||'')&&/Einstellungen, „Uhr an der Pumpe“/.test(m||''));
await w(3500);const h=txt();
pruefe('Heute, danach und an jedem weiteren Tag','ein Hinweis, dass die Pumpe eine andere Zeit zeigt oder die Frage, ob sie umgestellt ist',h.slice(0,170),/Uhr an der Pumpe|andere Zeit|umgestellt/.test(h));
pruefe('in der Datei','abstand 0 bleibt bis Testende',JSON.stringify(datenDatei().pumpenuhr.at(-1)),true);
`);
