#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

typedef void (^MnnLlmStreamCallback)(NSString *chunk);

@interface MnnLlmBridge : NSObject

+ (instancetype)sharedInstance;

- (NSString *)createInstance:(NSString *)modelPath configJson:(NSString *)configJson;
- (void)releaseInstance:(NSString *)instanceId;
- (void)chat:(NSString *)instanceId input:(NSString *)input onStream:(MnnLlmStreamCallback)callback;

@end

NS_ASSUME_NONNULL_END

