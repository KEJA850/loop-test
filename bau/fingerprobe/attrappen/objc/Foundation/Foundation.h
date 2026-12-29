// Attrappe, nur zum Übersetzen von UITests/Handspiel.m unter Linux. Nach Apples Foundation.
#pragma once
#define NS_ASSUME_NONNULL_BEGIN _Pragma("clang assume_nonnull begin")
#define NS_ASSUME_NONNULL_END _Pragma("clang assume_nonnull end")
typedef signed char BOOL;
#define YES ((BOOL)1)
#define NO ((BOOL)0)
#define nil ((id)0)
#define Nil ((Class)0)
typedef unsigned long NSUInteger;
typedef struct { unsigned long state; id __unsafe_unretained *itemsPtr; unsigned long *mutationsPtr; unsigned long extra[5]; } NSFastEnumerationState;
void free(void *was);
@protocol NSObject
- (BOOL)respondsToSelector:(SEL)auswahl;
@end
__attribute__((objc_root_class)) @interface NSObject <NSObject>
+ (instancetype)alloc;
- (instancetype)init;
+ (BOOL)instancesRespondToSelector:(SEL)auswahl;
@end
@interface NSString : NSObject
- (NSString *)stringByAppendingString:(NSString *)mehr;
@end
@interface NSConstantString : NSString
@end
@interface NSNumber : NSObject
@property (readonly) double doubleValue;
@end
@interface NSArray<__covariant T> : NSObject
@property (readonly) NSUInteger count;
@property (readonly) T lastObject;
- (T)objectAtIndexedSubscript:(NSUInteger)stelle;
- (NSString *)componentsJoinedByString:(NSString *)mit;
- (NSUInteger)countByEnumeratingWithState:(NSFastEnumerationState *)stand objects:(id __unsafe_unretained [])platz count:(NSUInteger)anzahl;
@end
@interface NSMutableArray<T> : NSArray<T>
+ (instancetype)array;
- (void)addObject:(T)neues;
@end
@interface NSError : NSObject
@property (readonly, copy) NSString *localizedDescription;
@end
@interface NSException : NSObject
@property (readonly, copy) NSString *name;
@property (readonly, copy) NSString *reason;
@end
Class NSClassFromString(NSString *name);
NSString *NSStringFromSelector(SEL auswahl);
typedef struct schlange *dispatch_queue_t;
dispatch_queue_t dispatch_get_main_queue(void);
void dispatch_async(dispatch_queue_t wo, void (^was)(void));
