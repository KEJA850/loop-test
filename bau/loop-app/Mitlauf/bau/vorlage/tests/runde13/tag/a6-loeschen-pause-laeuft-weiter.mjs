// Löscht sie eine Umstellung, die eine andere abgelöst hat, gilt die davor wieder. Die Löschfrage muss das sagen.
import { beweis } from './gemein.mjs';
await beweis('Löschfrage nennt, was danach wieder gilt', `
const frage=(w,id)=>{leer();W.eintraege=w;S=start();zeichne();oeffne(id);k("loeschen");return S.frage?.text||"(keine Frage)"};
const P=(id,art,min,mehr={})=>({id,typ:"Pumpe",art,zeit:min,eingabe:0,text:art==="Pausiert"?"":"0,40 IE/h",...(art==="Pausiert"?{}:{rate:.4}),...mehr});
const gut=(was,soll,t,ja,nein)=>pruefe(was,soll,t,(!ja||ja.test(t))&&(!nein||!nein.test(t)));
gut("Weniger löschen, davor offene Pause","Pause läuft weiter",frage([P(1,"Pausiert",um(10,0)),P(2,"Weniger",um(11,0),{bis:um(12,0)})],2),/Pause von 10:00 läuft dann weiter.*Läuft wieder/);
gut("Mehr löschen, das noch läuft, davor offene Pause","Pause läuft weiter",frage([P(1,"Pausiert",um(10,0)),P(2,"Mehr",um(12,0),{bis:um(20,0)})],2),/Pause von 10:00 läuft dann weiter/);
gut("Weniger löschen, davor Weniger bis abends","das alte gilt wieder",frage([P(1,"Weniger",um(10,0),{bis:um(20,0)}),P(2,"Mehr",um(11,0),{bis:um(12,0)})],2),/„Weniger“ von 10:00 läuft dann weiter/,/Läuft wieder/);
gut("Mittleres löschen, danach kommt noch eins","gilt bis dahin",frage([P(1,"Pausiert",um(8,0)),P(2,"Weniger",um(9,0),{bis:um(9,30)}),P(3,"Mehr",um(11,0),{bis:um(12,0)})],2),/Pause von 08:00 gilt dann bis 11:00/,/läuft dann weiter/);
gut("Pause war schon vorher beendet","kein Zusatz",frage([P(1,"Pausiert",um(8,0),{bis:um(8,30),endeEingabe:0}),P(2,"Weniger",um(9,0),{bis:um(9,30)})],2),null,/dann (weiter|bis)/);
gut("Nur eine Umstellung","kein Zusatz",frage([P(2,"Weniger",um(9,0),{bis:um(9,30)})],2),null,/dann (weiter|bis)/);
gut("Pause selbst löschen, davor nichts","kein Zusatz",frage([P(2,"Pausiert",um(9,0))],2),null,/dann (weiter|bis)/);
`);
