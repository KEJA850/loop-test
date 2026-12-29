#import "Handspiel.h"
#import <CoreGraphics/CoreGraphics.h>
#import <objc/runtime.h>

// Namen aus dem Inneren von XCTest. Fehlt einer in dieser Fassung von Xcode, nennt `beginne:` die, die es stattdessen gibt.
@protocol InnererWeg <NSObject>
- (id)initForTouchAtPoint:(CGPoint)ort offset:(double)sekunden;
- (void)moveToPoint:(CGPoint)ort atOffset:(double)sekunden;
- (void)liftUpAtOffset:(double)sekunden;
@end

@protocol InnererAuftrag <NSObject>
- (id)initWithName:(NSString *)name interfaceOrientation:(long long)lage;
- (void)addPointerEventPath:(id)weg;
@end

@protocol InnererGeber <NSObject>
- (void)synthesizeEvent:(id)auftrag completion:(void (^)(BOOL ging, NSError *fehler))fertig;
@end

@protocol InneresGeraet <NSObject>
+ (id)sharedDevice;
- (id)eventSynthesizer;
@end

@implementation Handspiel

/// Was es statt eines fehlenden Namens gibt. Damit ist der nächste Versuch kein Raten.
+ (NSString *)namenVon:(Class)klasse {
    if (klasse == Nil) {
        return @"die Klasse gibt es nicht";
    }
    unsigned int anzahl = 0;
    Method *alle = class_copyMethodList(klasse, &anzahl);
    NSMutableArray<NSString *> *namen = [NSMutableArray array];
    for (unsigned int i = 0; i < anzahl; i++) {
        [namen addObject:NSStringFromSelector(method_getName(alle[i]))];
    }
    free(alle);
    return [namen componentsJoinedByString:@" "];
}

+ (NSString *)beginne:(NSArray<NSArray<NSNumber *> *> *)finger jederFuerSich:(BOOL)einzeln fertig:(void (^)(NSString *))fertig {
    Class wegklasse = NSClassFromString(@"XCPointerEventPath");
    Class auftragsklasse = NSClassFromString(@"XCSynthesizedEventRecord");
    if (![wegklasse instancesRespondToSelector:@selector(initForTouchAtPoint:offset:)] || ![wegklasse instancesRespondToSelector:@selector(liftUpAtOffset:)] ||
        ![wegklasse instancesRespondToSelector:@selector(moveToPoint:atOffset:)]) {
        return [@"XCPointerEventPath ist hier anders: " stringByAppendingString:[self namenVon:wegklasse]];
    }
    if (![auftragsklasse instancesRespondToSelector:@selector(initWithName:interfaceOrientation:)] ||
        ![auftragsklasse instancesRespondToSelector:@selector(addPointerEventPath:)]) {
        return [@"XCSynthesizedEventRecord ist hier anders: " stringByAppendingString:[self namenVon:auftragsklasse]];
    }
    Class geraeteklasse = NSClassFromString(@"XCUIDevice");
    id<InneresGeraet> geraet = [geraeteklasse respondsToSelector:@selector(sharedDevice)] ? [geraeteklasse sharedDevice] : nil;
    id<InnererGeber> geber = [geraet respondsToSelector:@selector(eventSynthesizer)] ? [geraet eventSynthesizer] : nil;
    if (![geber respondsToSelector:@selector(synthesizeEvent:completion:)]) {
        return [@"XCUIDevice gibt keinen Geber her: " stringByAppendingString:[self namenVon:geraeteklasse]];
    }
    @try {
        NSMutableArray *auftraege = [NSMutableArray array];
        for (NSArray<NSNumber *> *einer in finger) {
            id<InnererWeg> weg = [[wegklasse alloc] initForTouchAtPoint:CGPointMake(einer[0].doubleValue, einer[1].doubleValue) offset:einer[2].doubleValue];
            for (NSUInteger i = 4; i + 2 < einer.count; i += 3) {
                [weg moveToPoint:CGPointMake(einer[i].doubleValue, einer[i + 1].doubleValue) atOffset:einer[i + 2].doubleValue];
            }
            [weg liftUpAtOffset:einer[3].doubleValue];
            if (einzeln || auftraege.count == 0) {
                // 1 heißt Hochformat
                [auftraege addObject:[[auftragsklasse alloc] initWithName:@"Fingerprobe" interfaceOrientation:1]];
            }
            [(id<InnererAuftrag>)auftraege.lastObject addPointerEventPath:weg];
        }
        __block NSUInteger offen = auftraege.count;
        __block NSString *grund = nil;
        for (id auftrag in auftraege) {
            [geber synthesizeEvent:auftrag completion:^(BOOL ging, NSError *fehler) {
                dispatch_async(dispatch_get_main_queue(), ^{
                    if (fehler != nil) {
                        grund = fehler.localizedDescription;
                    } else if (!ging) {
                        grund = @"XCTest konnte nicht tippen";
                    }
                    offen -= 1;
                    if (offen == 0) {
                        fertig(grund);
                    }
                });
            }];
        }
        return nil;
    } @catch (NSException *ausnahme) {
        return ausnahme.reason != nil ? ausnahme.reason : ausnahme.name;
    }
}

@end
