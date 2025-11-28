#import "MnnLlmBridge.h"
#import "llm_core/LLMInferenceEngineWrapper.h"

@implementation MnnLlmBridge {
    NSMutableDictionary<NSString *, LLMInferenceEngineWrapper *> *_instances;
    int _nextId;
    NSLock *_lock;
}

+ (instancetype)sharedInstance {
    static MnnLlmBridge *sharedInstance = nil;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        sharedInstance = [[self alloc] init];
    });
    return sharedInstance;
}

- (instancetype)init {
    self = [super init];
    if (self) {
        _instances = [NSMutableDictionary dictionary];
        _nextId = 1;
        _lock = [[NSLock alloc] init];
    }
    return self;
}

- (NSString *)createInstance:(NSString *)modelPath configJson:(NSString *)configJson {
    [_lock lock];
    int id = _nextId++;
    NSString *idStr = [NSString stringWithFormat:@"%d", id];
    
    LLMInferenceEngineWrapper *wrapper = [[LLMInferenceEngineWrapper alloc] init];
    [wrapper loadModel:modelPath completion:^(BOOL success) {
        if (success && configJson && configJson.length > 0) {
            // Set configuration after model is loaded
            [wrapper setConfigWithJSONString:configJson];
        }
        NSLog(@"[MnnLlm] Model loaded: %d", success);
    }];
    
    _instances[idStr] = wrapper;
    [_lock unlock];
    return idStr;
}

- (void)releaseInstance:(NSString *)instanceId {
    [_lock lock];
    [_instances removeObjectForKey:instanceId];
    [_lock unlock];
}

- (void)chat:(NSString *)instanceId input:(NSString *)input onStream:(MnnLlmStreamCallback)callback {
    LLMInferenceEngineWrapper *wrapper = _instances[instanceId];
    if (wrapper) {
        [wrapper processInput:input withStreamHandler:^(NSString *chunk) {
            if (callback) callback(chunk);
        }];
    }
}
@end

