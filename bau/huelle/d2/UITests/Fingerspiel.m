#import "Fingerspiel.h"
#import <CoreGraphics/CoreGraphics.h>

// Namen aus dem Inneren von XCTest, so wie WebDriverAgent sie benutzt. Fehlt einer in dieser Xcode-Fassung, sagt `tippe:` das.
@protocol InnererFinger <NSObject>
- (id)initForTouchAtPoint:(CGPoint)ort offset:(double)sekunden;
- (void)liftUpAtOffset:(double)sekunden;
@end

@protocol InnererSatz <NSObject>
- (id)initWithName:(NSString *)name interfaceOrientation:(long long)lage;
- (void)addPointerEventPath:(id)finger;
@end

@protocol InnererGeber <NSObject>
- (void)synthesizeEvent:(id)satz completion:(void (^)(BOOL ging, NSError *fehler))fertig;
@end

@protocol InneresGeraet <NSObject>
+ (id)sharedDevice;
- (id)eventSynthesizer;
@end

@implementation Fingerspiel

+ (NSString *)tippe:(NSArray<NSArray<NSNumber *> *> *)finger {
    Class fingerklasse = NSClassFromString(@"XCPointerEventPath");
    Class satzklasse = NSClassFromString(@"XCSynthesizedEventRecord");
    if (![fingerklasse instancesRespondToSelector:@selector(initForTouchAtPoint:offset:)] ||
        ![fingerklasse instancesRespondToSelector:@selector(liftUpAtOffset:)] ||
        ![satzklasse instancesRespondToSelector:@selector(initWithName:interfaceOrientation:)] ||
        ![satzklasse instancesRespondToSelector:@selector(addPointerEventPath:)]) {
        return @"XCPointerEventPath oder XCSynthesizedEventRecord ist hier anders";
    }
    Class geraeteklasse = NSClassFromString(@"XCUIDevice");
    id<InneresGeraet> geraet = [geraeteklasse respondsToSelector:@selector(sharedDevice)] ? [geraeteklasse sharedDevice] : nil;
    if (![geraet respondsToSelector:@selector(eventSynthesizer)]) {
        return @"eventSynthesizer gibt es hier nicht";
    }
    id<InnererGeber> geber = [geraet eventSynthesizer];
    if (![geber respondsToSelector:@selector(synthesizeEvent:completion:)]) {
        return @"synthesizeEvent:completion: gibt es hier nicht";
    }
    @try {
        // 1 heisst Hochformat
        id<InnererSatz> satz = [[satzklasse alloc] initWithName:@"Zwei Finger" interfaceOrientation:1];
        for (NSArray<NSNumber *> *einer in finger) {
            CGPoint ort = CGPointMake(einer[0].doubleValue, einer[1].doubleValue);
            id<InnererFinger> weg = [[fingerklasse alloc] initForTouchAtPoint:ort offset:einer[2].doubleValue];
            [weg liftUpAtOffset:einer[3].doubleValue];
            [satz addPointerEventPath:weg];
        }
        __block BOOL istFertig = NO;
        __block NSString *grund = nil;
        [geber synthesizeEvent:satz completion:^(BOOL ging, NSError *fehler) {
            dispatch_async(dispatch_get_main_queue(), ^{
                grund = fehler != nil ? fehler.localizedDescription : ging ? nil : @"XCTest konnte nicht tippen";
                istFertig = YES;
            });
        }];
        NSDate *ende = [NSDate dateWithTimeIntervalSinceNow:15];
        while (!istFertig && ende.timeIntervalSinceNow > 0) {
            [[NSRunLoop currentRunLoop] runUntilDate:[NSDate dateWithTimeIntervalSinceNow:0.01]];
        }
        return istFertig ? grund : @"XCTest antwortet nach 15 Sekunden nicht";
    } @catch (NSException *ausnahme) {
        return ausnahme.reason != nil ? ausnahme.reason : ausnahme.name;
    }
}

@end
