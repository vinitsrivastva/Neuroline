#import "WhisperCppBridge.h"

#import <Foundation/Foundation.h>
#include <cstring>
#include <cstdint>
#include <vector>

#if __has_include(<whisper/whisper.h>)
#import <whisper/whisper.h>
#define NEUROLINE_WHISPER_AVAILABLE 1
#elif __has_include(<whisper.h>)
#import <whisper.h>
#define NEUROLINE_WHISPER_AVAILABLE 1
#else
#define NEUROLINE_WHISPER_AVAILABLE 0
#endif

@interface WhisperCppBridge () {
#if NEUROLINE_WHISPER_AVAILABLE
    struct whisper_context *context;
#endif
}
@end

@implementation WhisperCppTranscriptionMetrics

- (instancetype)initWithText:(NSString *)text
    averageTokenProbability:(float)averageTokenProbability
      maxNoSpeechProbability:(float)maxNoSpeechProbability
            spokenTokenCount:(NSInteger)spokenTokenCount {
    self = [super init];
    if (self) {
        _text = [text copy];
        _averageTokenProbability = averageTokenProbability;
        _maxNoSpeechProbability = maxNoSpeechProbability;
        _spokenTokenCount = spokenTokenCount;
    }
    return self;
}

@end

@implementation WhisperCppBridge

- (instancetype)init {
    self = [super init];
    if (self) {
#if NEUROLINE_WHISPER_AVAILABLE
        context = nullptr;
#endif
    }
    return self;
}

- (BOOL)initModelWithPath:(NSString *)modelPath {
#if !NEUROLINE_WHISPER_AVAILABLE
    (void)modelPath;
    return NO;
#else
    if (context != nullptr) {
        return YES;
    }

    if (modelPath.length == 0) {
        return NO;
    }

    const char *modelPathC = modelPath.UTF8String;
    if (modelPathC == nullptr) {
        return NO;
    }

    struct whisper_context_params cparams = whisper_context_default_params();
    context = whisper_init_from_file_with_params(modelPathC, cparams);
    return context != nullptr;
#endif
}

- (WhisperCppTranscriptionMetrics *)transcribeAudioWithMetricsAtPath:(NSString *)audioPath {
#if !NEUROLINE_WHISPER_AVAILABLE
    (void)audioPath;
    return nil;
#else
    if (context == nullptr || audioPath.length == 0) {
        return nil;
    }

    NSError *readError = nil;
    NSData *data = [NSData dataWithContentsOfFile:audioPath options:0 error:&readError];
    if (data == nil || data.length <= 44) {
        return nil;
    }

    const uint8_t *bytes = (const uint8_t *)data.bytes;

    const BOOL riff = (memcmp(bytes, "RIFF", 4) == 0);
    const BOOL wave = (memcmp(bytes + 8, "WAVE", 4) == 0);
    if (!riff || !wave) {
        return nil;
    }

    uint16_t numChannels = 0;
    uint32_t sampleRate = 0;
    uint16_t bitsPerSample = 0;
    uint32_t dataOffset = 0;
    uint32_t dataSize = 0;

    uint32_t cursor = 12;
    while (cursor + 8 <= data.length) {
        const char *chunkId = (const char *)(bytes + cursor);
        const uint32_t chunkSize = *(const uint32_t *)(bytes + cursor + 4);
        const uint32_t chunkDataOffset = cursor + 8;

        if (chunkDataOffset + chunkSize > data.length) {
            break;
        }

        if (memcmp(chunkId, "fmt ", 4) == 0 && chunkSize >= 16) {
            const uint16_t audioFormat = *(const uint16_t *)(bytes + chunkDataOffset + 0);
            numChannels = *(const uint16_t *)(bytes + chunkDataOffset + 2);
            sampleRate = *(const uint32_t *)(bytes + chunkDataOffset + 4);
            bitsPerSample = *(const uint16_t *)(bytes + chunkDataOffset + 14);
            if (audioFormat != 1) {
                return nil;
            }
        } else if (memcmp(chunkId, "data", 4) == 0) {
            dataOffset = chunkDataOffset;
            dataSize = chunkSize;
            break;
        }

        cursor = chunkDataOffset + chunkSize + (chunkSize % 2);
    }

    if (dataOffset == 0 || dataSize == 0 || numChannels != 1 || sampleRate != 16000 || bitsPerSample != 16) {
        return nil;
    }

    const int16_t *pcm = (const int16_t *)(bytes + dataOffset);
    const int sampleCount = (int)(dataSize / sizeof(int16_t));
    if (sampleCount <= 0) {
        return nil;
    }

    std::vector<float> pcmf32((size_t)sampleCount);
    constexpr float scale = 1.0f / 32768.0f;
    for (int i = 0; i < sampleCount; i++) {
        pcmf32[(size_t)i] = (float)pcm[i] * scale;
    }

#if DEBUG
    NSLog(@"Recording duration: %.1f sec", (double)sampleCount / 16000.0);
    NSLog(@"Input sample rate: %u", sampleRate);
    NSLog(@"Whisper sample rate: 16000");
    NSLog(@"Channels: %u", numChannels);
    NSLog(@"Samples: %d", sampleCount);
#endif

    struct whisper_full_params params = whisper_full_default_params(WHISPER_SAMPLING_GREEDY);
    params.print_realtime = false;
    params.print_progress = false;
    params.print_timestamps = false;
    params.print_special = false;
    params.translate = false;
    params.no_timestamps = true;
    params.single_segment = false;
    params.language = "en";
    params.suppress_blank = true;
    params.suppress_nst = true;
    params.no_speech_thold = 0.6f;
    params.logprob_thold = -1.0f;

    if (whisper_full(context, params, pcmf32.data(), sampleCount) != 0) {
        return nil;
    }

    const int nSegments = whisper_full_n_segments(context);
    if (nSegments <= 0) {
        return nil;
    }

    NSMutableString *result = [NSMutableString string];
    float maxNoSpeechProbability = 0.0f;
    float tokenProbabilitySum = 0.0f;
    NSInteger spokenTokenCount = 0;

    for (int i = 0; i < nSegments; i++) {
        const float noSpeechProbability = whisper_full_get_segment_no_speech_prob(context, i);
        if (noSpeechProbability > maxNoSpeechProbability) {
            maxNoSpeechProbability = noSpeechProbability;
        }

        const int nTokens = whisper_full_n_tokens(context, i);
        for (int j = 0; j < nTokens; j++) {
            const whisper_token_data tokenData = whisper_full_get_token_data(context, i, j);
            const char *tokenText = whisper_full_get_token_text(context, i, j);
            if (tokenText == nullptr || tokenText[0] == '\0') {
                continue;
            }
            if (tokenText[0] == '[') {
                continue;
            }

            tokenProbabilitySum += tokenData.p;
            spokenTokenCount += 1;
        }

        const char *text = whisper_full_get_segment_text(context, i);
        if (text == nullptr) {
            continue;
        }

        NSString *segment = [[NSString stringWithUTF8String:text] stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
        if (segment.length == 0) {
            continue;
        }

        if (result.length > 0) {
            [result appendString:@" "];
        }
        [result appendString:segment];
    }

    const float averageTokenProbability = spokenTokenCount > 0
        ? (tokenProbabilitySum / (float)spokenTokenCount)
        : 0.0f;

    return [[WhisperCppTranscriptionMetrics alloc] initWithText:result.copy
                                        averageTokenProbability:averageTokenProbability
                                          maxNoSpeechProbability:maxNoSpeechProbability
                                                spokenTokenCount:spokenTokenCount];
#endif
}

- (void)releaseModel {
#if NEUROLINE_WHISPER_AVAILABLE
    if (context != nullptr) {
        whisper_free(context);
        context = nullptr;
    }
#endif
}

- (void)dealloc {
    [self releaseModel];
}

@end
