#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

/// Mehrere Finger zugleich, jeder mit eigenem Weg und eigener Zeit. Nach außen bietet XCTest das nicht an, innen kann es das.
/// Nur im Testziel, in die App kommt davon nichts.
@interface Handspiel : NSObject
/// Je Finger: x, y, aufsetzen, loslassen, danach beliebig oft x, y, wann. Orte in Punkten des Bildschirms, Zeiten in Sekunden ab jetzt.
/// - jederFuerSich: Jeder Finger wird als eigener Auftrag losgeschickt, alle im selben Moment. Sonst sind alle ein Auftrag.
/// - fertig: `nil`, oder warum es nicht ging. Kommt auf dem Hauptfaden.
/// Gibt gleich zurück, was in dieser Fassung von Xcode fehlt, dann kommt `fertig` nie.
+ (nullable NSString *)beginne:(NSArray<NSArray<NSNumber *> *> *)finger jederFuerSich:(BOOL)einzeln fertig:(void (^)(NSString *_Nullable grund))fertig;
@end

NS_ASSUME_NONNULL_END
