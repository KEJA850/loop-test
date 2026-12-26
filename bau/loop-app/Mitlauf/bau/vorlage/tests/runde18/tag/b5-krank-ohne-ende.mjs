// Krank seit gestern 20:01, noch kein Ende, so wie die App es selbst rät („Das Ende geht auch später“). Gestern ist schon als besonderer Tag markiert
import { beweis } from './gemein.mjs';
await beweis('Krank ohne Ende: heute zählt still mit', `
const blattMit=(gestern)=>{lage("normal");S=start();zeichne();if(gestern){k("tab","verlauf");k("besonders","Gestern")}S=start();zeichne();k("notiz");k("notizart","krank");k("zeit","eintrag");uhrStellen(um(20,1)-1440);k("zeitok");return bl()};
let t=blattMit(true);pruefe("Gestern markiert, heute nicht, kein Ende","Satz, dass heute trotzdem mitzählt",t,/zähl(t|en) beim Vergleich trotzdem mit/.test(t));
t=blattMit(false);pruefe("nichts markiert, kein Ende","„Diese Tage zählen“, denn sie ist heute noch krank",t,/Diese Tage zählen beim Vergleich trotzdem mit/.test(t));
`);
