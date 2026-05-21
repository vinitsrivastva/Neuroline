#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

@interface WhisperCppTranscriptionMetrics : NSObject

@property (nonatomic, copy, readonly) NSString *text;
/// Mean token probability across decoded speech tokens (0…1).
@property (nonatomic, readonly) float averageTokenProbability;
/// Highest segment-level no-speech probability from Whisper (0…1).
@property (nonatomic, readonly) float maxNoSpeechProbability;
@property (nonatomic, readonly) NSInteger spokenTokenCount;

- (instancetype)initWithText:(NSString *)text
    averageTokenProbability:(float)averageTokenProbability
      maxNoSpeechProbability:(float)maxNoSpeechProbability
            spokenTokenCount:(NSInteger)spokenTokenCount;

@end

@interface WhisperCppBridge : NSObject

- (BOOL)initModelWithPath:(NSString *)modelPath;
- (nullable WhisperCppTranscriptionMetrics *)transcribeAudioWithMetricsAtPath:(NSString *)audioPath;
- (void)releaseModel;

@end

NS_ASSUME_NONNULL_END
