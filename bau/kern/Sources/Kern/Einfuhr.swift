// Wer `import Kern` schreibt, hat damit auch `Zeitpunkt`, `EchtePlatte` und den Rest der Grundlage.
// Ohne das eigene Modul (`anschluss.py`, `absturz.py`) liegt alles im selben, dann gibt es nichts einzufuehren.
#if canImport(Grundlage)
@_exported import Grundlage
#endif
