// Die Rückfrage lässt einen Eintrag weg, wenn dessen Uhrzeit zufällig schon im Text steht, zum Beispiel weil sie Dosis und Pause in derselben Minute notiert hat
import { beweis } from './gemein.mjs';
await beweis('Geänderter Eintrag wird nicht genannt, weil seine Uhrzeit schon für etwas anderes dasteht', `
const lauf=t=>{leer();mahl("45","4",null,{pen:1});fertig();const id=neuest().id;pausiert(t);oeffne(id);const davor=bl();const f=mahl("60","6",um(10,41),{verz:["3","4"]});fertig();oeffne(id);const danach=bl();return [davor!==danach,(f.match(/Auch der Eintrag von 12:41[^/]*/)||["nicht genannt"])[0],f,(danach.match(/Noch offen:[^.]*\\./)||[""])[0]]};
const g=lauf(um(12,36));pruefe("Gegenprobe: Pause um 12:36, Mahlzeit um 12:41, dann verzögerter Bolus von 10:41","Mahlzeit von 12:41 wird genannt",g[1],g[0]&&g[1]!=="nicht genannt");
const h=lauf(um(12,41));pruefe("Pause und Mahlzeit beide um 12:41","Mahlzeit von 12:41 wird genannt, denn in ihrem Eintrag steht danach „"+h[3]+"“",h[1]+" | ganze Rückfrage: "+h[2],h[0]&&h[1]!=="nicht genannt");
`);
