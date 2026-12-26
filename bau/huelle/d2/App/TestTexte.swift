// Die Testsätze stehen nur hier (T19). Die Datei kommt bei test und pruef auch ins Widget (T5).
enum TestTexte {
    static let marke = "MITLAUF_TESTFASSUNG_AKTIV"
    static let keinInsulin = "Loop Test gibt kein Insulin ab"
    static let nichtBetroffen = "Deine Pumpe ist nicht betroffen"
    #if PRUEFBAU
    static let pruefbau = "MITLAUF_PRUEFBAU"
    #endif
}
