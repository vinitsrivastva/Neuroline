#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

@interface LlamaCppGenerationBridge : NSObject

- (BOOL)initModelWithPath:(NSString *)modelPath;
- (nullable NSString *)generateWithPrompt:(NSString *)prompt
                                maxTokens:(NSInteger)maxTokens
                              temperature:(double)temperature;
- (void)releaseModel;
- (BOOL)isLoaded;
- (NSString *)lastFailureReason;

@end

NS_ASSUME_NONNULL_END
