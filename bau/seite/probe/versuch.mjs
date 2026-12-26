import { oeffneApp } from './app.mjs';
const a = await oeffneApp({});
await a.js('probe.n=0;nacht.addEventListener("change",()=>probe.n++)');
console.log(await a.js('nacht.matches'));
for (const v of ['light', 'dark', 'light']) { await a.send('Emulation.setEmulatedMedia', { features: [{ name: 'prefers-color-scheme', value: v }] }); await a.ruhe(); console.log(v, await a.js('[nacht.matches,probe.n,T.className]')); }
await a.zu();
