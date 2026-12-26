// Verbindung zu Chrome. Selten scheitert sie, dann noch einmal. Wer nur auf „offen“ wartet, wartet sonst, bis ihn der Läufer abbricht
export async function verbinde(adresse) {
  for (let versuch = 0; versuch < 5; versuch++) {
    const ws = new WebSocket(adresse);
    const offen = await new Promise(r => {
      const wecker = setTimeout(() => r(false), 10000);
      ws.onopen = () => { clearTimeout(wecker); r(true); };
      ws.onerror = ws.onclose = () => { clearTimeout(wecker); r(false); };
    });
    if (offen) return ws;
    try { ws.close(); } catch { /* war nie offen */ }
    await new Promise(r => setTimeout(r, 300));
  }
  throw Error('Chrome nimmt keine Verbindung an');
}
