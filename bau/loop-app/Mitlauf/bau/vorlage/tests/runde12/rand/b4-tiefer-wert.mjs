// Zucker 40 bis 69 mg/dL liegt im Messbereich, ist aber tief. Gibt es eine Lage, die zeigt, was dann dasteht?
import { beweis } from './lauf.mjs';
await beweis('Werte von 40 bis 69', `
const l=[...LAGE.options].map(o=>{lage(o.value);return [o.value,T.querySelector('.zucker b')?.innerText,T.querySelector('.zucker .lage')?.innerText.replace(/\\s+/g,' ')]}).filter(x=>x[1]&&/\\d/.test(x[1]));
const arten=[...new Set(l.map(x=>x[1]+' '+x[2]))];
pruefe('alle Zahlen, die auf Heute vorkommen','eine davon zwischen 40 und 69, mit einem Wort wie „tief“',arten.join(' | '),l.some(x=>+x[1]>=40&&+x[1]<70&&/tief/.test(x[2])));
`);
