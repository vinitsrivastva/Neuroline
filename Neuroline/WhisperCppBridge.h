#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

@interface WhisperCppBridge : NSObject

- (BOOL)initModelWithPath:(NSString *)modelPath;
- (NSString *)transcribeAudioAtPath:(NSString *)audioPath;
- (void)releaseModel;

@end

NS_ASSUME_NONNULL_END
