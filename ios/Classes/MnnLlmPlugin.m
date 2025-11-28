#import "MnnLlmPlugin.h"
#import "MnnLlmBridge.h"

@interface MnnLlmPlugin () <FlutterStreamHandler>
@property (nonatomic, strong) FlutterMethodChannel *channel;
@property (nonatomic, strong) FlutterEventChannel *eventChannel;
@property (nonatomic, strong) NSMutableDictionary<NSString *, FlutterEventSink> *sinks;
@end

@implementation MnnLlmPlugin

+ (void)registerWithRegistrar:(NSObject<FlutterPluginRegistrar>*)registrar {
  FlutterMethodChannel* channel = [FlutterMethodChannel
      methodChannelWithName:@"mnn_llm"
            binaryMessenger:[registrar messenger]];
  MnnLlmPlugin* instance = [[MnnLlmPlugin alloc] init];
  instance.channel = channel;
  instance.sinks = [NSMutableDictionary dictionary];
  
  FlutterEventChannel* eventChannel = [FlutterEventChannel
      eventChannelWithName:@"mnn_llm/stream"
           binaryMessenger:[registrar messenger]];
  [eventChannel setStreamHandler:instance];
  instance.eventChannel = eventChannel;

  [registrar addMethodCallDelegate:instance channel:channel];
}

- (void)handleMethodCall:(FlutterMethodCall*)call result:(FlutterResult)result {
  if ([@"createInstance" isEqualToString:call.method]) {
      NSString *modelPath = call.arguments[@"modelPath"];
      if (!modelPath) {
          result([FlutterError errorWithCode:@"INVALID_ARG" message:@"Model path required" details:nil]);
          return;
      }
      
      // Extract config map and convert to JSON string
      NSDictionary *configMap = call.arguments[@"config"];
      NSString *configJson = @"{}";
      if (configMap) {
          NSError *error;
          NSData *jsonData = [NSJSONSerialization dataWithJSONObject:configMap options:0 error:&error];
          if (jsonData && !error) {
              configJson = [[NSString alloc] initWithData:jsonData encoding:NSUTF8StringEncoding];
          }
      }
      
      NSString *id = [[MnnLlmBridge sharedInstance] createInstance:modelPath configJson:configJson];
      if (id) {
          result(id);
      } else {
          result([FlutterError errorWithCode:@"CREATE_FAIL" message:@"Failed to create instance" details:nil]);
      }
  } 
  else if ([@"releaseInstance" isEqualToString:call.method]) {
      NSString *instanceId = call.arguments[@"instanceId"];
      [[MnnLlmBridge sharedInstance] releaseInstance:instanceId];
      result(nil);
  } 
  else if ([@"chat" isEqualToString:call.method]) {
      NSString *instanceId = call.arguments[@"instanceId"];
      NSString *input = call.arguments[@"input"];
      
      [[MnnLlmBridge sharedInstance] chat:instanceId input:input onStream:^(NSString *chunk) {
          FlutterEventSink sink = self.sinks[instanceId];
          if (sink) {
              sink(chunk);
          }
      }];
      result(nil);
  } 
  else {
    result(FlutterMethodNotImplemented);
  }
}

#pragma mark - FlutterStreamHandler

- (FlutterError*)onListenWithArguments:(id)arguments eventSink:(FlutterEventSink)events {
    NSString *instanceId = arguments;
    if (instanceId && events) {
        self.sinks[instanceId] = events;
    }
    return nil;
}

- (FlutterError*)onCancelWithArguments:(id)arguments {
    NSString *instanceId = arguments;
    if (instanceId) {
        [self.sinks removeObjectForKey:instanceId];
    }
    return nil;
}

@end

