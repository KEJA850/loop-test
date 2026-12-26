import { beweis } from './starter.mjs';
await beweis('Namensfeld: Verschwindet eine Meldung, verliert das Feld die Eingabe', async c => {
  await c.js(`kleid('klar');nu();kl('eintragen');ti('45');kl('art','Pumpe');kl('pumpe','Pausiert');kl('fragen');kl('ja');kl('essen');kl('favneu');T.querySelector('input').focus();1`);
  await c.tippe('Kar'); const vor = await c.js(`T.querySelector('input').value`); await c.w(3500); for (const b of 'toffel') await c.tippe(b); const nach = await c.js(`({v:T.querySelector('input').value,f:document.activeElement===T.querySelector('input')})`);
  return [{ was: 'Pumpe notiert, gleich danach Essen wirkt, Neues anlegen, Name „Kartoffel“ tippen. Nach 3,2 Sekunden geht die Meldung weg', erwartet: 'Im Feld steht „Kartoffel“, die Schreibmarke bleibt', geliefert: `vorher „${vor}“, am Ende „${nach.v}“, Feld ist ${nach.f ? 'noch' : 'nicht mehr'} ausgewählt`, gut: nach.v === 'Kartoffel' }]; });
