const { beweis } = await import('../tag/lauf.mjs');
await beweis('rand-1: Hinweis bleibt stehen, bis sie „Verstanden“ tippt', `
lage('sommer');k('pumpenuhr','nein');k('vor','+60');k('zeitok');await w(4000);const f=frageText();
pruefe('4 Sekunden nach „Nein, eine andere“','steht noch da, dass sie späteres Umstellen eintragen muss',f,/später um/.test(f)&&/Einstellungen/.test(f));
k('ja');pruefe('danach','Heute ohne Frage, kein neuer Stand',frageText()+'|'+datenDatei().pumpenuhr.length,frageText()==='');
lage('sommer');k('pumpenuhr','ja');k('zeitok');pruefe('„Ja, dieselbe“','kein Zusatz',frageText()+'|'+S.meldung,!/später um/.test(frageText()));
`);
