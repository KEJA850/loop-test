// Genau eine Fassung muss gesetzt sein, sonst bricht jeder Bau ab. Liegt in Loop und im Widget (T5, T6).
#if TESTFASSUNG && VOLLFASSUNG
#error("TESTFASSUNG und VOLLFASSUNG zugleich")
#endif
#if !TESTFASSUNG && !VOLLFASSUNG
#error("Keine Fassung gewählt")
#endif
#if PRUEFBAU && !TESTFASSUNG
#error("PRUEFBAU gehört nur zu TESTFASSUNG")
#endif
#if AUTOMATIK_GESPERRT && !VOLLFASSUNG
#error("AUTOMATIK_GESPERRT gehört nur zu VOLLFASSUNG")
#endif
