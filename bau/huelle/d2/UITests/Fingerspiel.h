#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

/// Mehrere Finger zugleich, jeder mit eigenem Ort und eigener Zeit. Das bietet XCTest nach aussen nicht an, innen kann es das.
/// Nur im Testziel. In die App kommt davon nichts.
@interface Fingerspiel : NSObject
/// Je Finger vier Zahlen: x, y, aufsetzen, loslassen. Orte in Punkten des Bildschirms, Zeiten in Sekunden ab jetzt.
/// Wartet, bis alles getippt ist. Gibt zurueck, warum es nicht ging, sonst nil.
+ (nullable NSString *)tippe:(NSArray<NSArray<NSNumber *> *> *)finger;
@end

NS_ASSUME_NONNULL_END
