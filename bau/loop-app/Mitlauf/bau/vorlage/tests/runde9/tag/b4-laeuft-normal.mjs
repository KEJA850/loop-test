import { beweis } from './lauf.mjs';
await beweis('Früheres Ende nachgetragen, Pumpe ist gerade pausiert: „Läuft deine Pumpe wieder normal?“ mit „Ja, läuft“', `

lage("normal");basal("Weniger","0,4","1",120);const id=W.eintraege[0].id;pause(30);k("tab","verlauf");k("oeffne",id);k("laeuft",id);for(let i=0;i<6;i++)k("vor","+5");k("zeitok");
const f=S.frage.titel+" | "+glatt(S.frage.text)+" | Knopf: "+S.frage.ja;
pruefe("Frage zum Ende um 11:11, Pumpe seit 12:11 pausiert","fragt nach dem Ende von damals, nicht ob die Pumpe jetzt läuft",f,!/Läuft deine Pumpe wieder normal|Ja, läuft/.test(f));
`);
