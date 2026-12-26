// Platzhalter. Die fertige App liegt auf dem Zweig fertig, nur im privaten Projekt (T0). Hier steht nur so viel, dass die Skripte alle vier Fassungen prüfen können.
enum FertigStart {
    static let titel = "Loop"
    #if AUTOMATIK_GESPERRT
    static let gesperrt = "MITLAUF_AUTOMATIK_GESPERRT"   // Tor 3 erkennt daran den Bau für den Umstieg
    #endif
}
