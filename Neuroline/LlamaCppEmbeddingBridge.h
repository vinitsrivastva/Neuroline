#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

@interface LlamaCppEmbeddingBridge : NSObject

- (BOOL)initModelWithPath:(NSString *)modelPath;
- (nullable NSData *)embedText:(NSString *)text;
- (void)releaseModel;
- (NSInteger)embeddingDimensions;
- (BOOL)isModelReady;
- (NSString *)lastFailureReason;

@end

NS_ASSUME_NONNULL_END
