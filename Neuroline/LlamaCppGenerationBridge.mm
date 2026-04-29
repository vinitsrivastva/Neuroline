#import "LlamaCppGenerationBridge.h"
#include <vector>
#include <string>

#if __has_include(<llama/llama.h>)
#import <llama/llama.h>
#define NEUROLINE_HAS_LLAMA_CPP 1
#elif __has_include(<llama.h>)
#import <llama.h>
#define NEUROLINE_HAS_LLAMA_CPP 1
#else
#define NEUROLINE_HAS_LLAMA_CPP 0
#endif

@implementation LlamaCppGenerationBridge {
#if NEUROLINE_HAS_LLAMA_CPP
    struct llama_model * _model;
    struct llama_context * _context;
    int32_t _maxBatchTokens;
#endif
    NSString * _lastFailureReason;
}

- (instancetype)init {
    self = [super init];
    if (self) {
        _lastFailureReason = @"Not initialized.";
#if NEUROLINE_HAS_LLAMA_CPP
        _model = nullptr;
        _context = nullptr;
        _maxBatchTokens = 256;
#endif
    }
    return self;
}

- (BOOL)initModelWithPath:(NSString *)modelPath {
#if NEUROLINE_HAS_LLAMA_CPP
    if (modelPath.length == 0) {
        _lastFailureReason = @"Model path is empty.";
        return NO;
    }
    [self releaseModel];
    llama_backend_init();
    struct llama_model_params modelParams = llama_model_default_params();
    modelParams.use_mmap = true;
    #if DEBUG
    NSLog(@"🧠 [GenerationBridge] before llama_model_load_from_file path=%@", modelPath);
    #endif
    _model = llama_model_load_from_file(modelPath.UTF8String, modelParams);
    #if DEBUG
    NSLog(@"🧠 [GenerationBridge] after llama_model_load_from_file model=%p", _model);
    #endif
    if (_model == nullptr) {
        #if DEBUG
        NSLog(@"❌ [GenerationBridge] model pointer is nil after load");
        #endif
        _lastFailureReason = @"llama_model_load_from_file returned null.";
        return NO;
    }
    #if DEBUG
    NSLog(@"✅ llama model pointer created");
    #endif
    struct llama_context_params contextParams = llama_context_default_params();
    contextParams.n_ctx = 2048;
    contextParams.n_batch = 1024;
    contextParams.n_threads = 2;
    #if DEBUG
    // Equivalent step for current llama.cpp API (llama_new_context_with_model older naming).
    NSLog(@"🧠 [GenerationBridge] before llama_new_context_with_model (llama_init_from_model)");
    #endif
    _context = llama_init_from_model(_model, contextParams);
    #if DEBUG
    NSLog(@"🧠 [GenerationBridge] after llama_new_context_with_model (llama_init_from_model) context=%p", _context);
    #endif
    if (_context == nullptr) {
        #if DEBUG
        NSLog(@"❌ [GenerationBridge] context pointer is nil after init");
        #endif
        _lastFailureReason = @"llama_init_from_model returned null context.";
        llama_model_free(_model);
        _model = nullptr;
        return NO;
    }
    #if DEBUG
    NSLog(@"✅ llama context pointer created");
    NSLog(@"🧠 [GenerationBridge] context n_batch=%d", contextParams.n_batch);
    NSLog(@"✅ [GenerationBridge] sampler initialization skipped in scaffold (no-op)");
    #endif
    _maxBatchTokens = contextParams.n_batch > 0 ? contextParams.n_batch : 256;
    _lastFailureReason = @"";
    #if DEBUG
    NSLog(@"✅ generation bridge init complete");
    NSLog(@"🧠 [GenerationBridge] before returning init success");
    #endif
    return YES;
#else
    (void) modelPath;
    _lastFailureReason = @"llama.h not available at compile time.";
    return NO;
#endif
}

- (NSString *)generateWithPrompt:(NSString *)prompt
                       maxTokens:(NSInteger)maxTokens
                     temperature:(double)temperature {
#if NEUROLINE_HAS_LLAMA_CPP
    #if DEBUG
    NSLog(@"🧠 Bridge generate called");
    #endif
    if (_model == nullptr || _context == nullptr) {
        #if DEBUG
        NSLog(@"❌ [GenerationBridge] model loaded=%d context loaded=%d", _model != nullptr, _context != nullptr);
        #endif
        _lastFailureReason = @"Model not loaded.";
        return nil;
    }
    #if DEBUG
    NSLog(@"🧠 [GenerationBridge] model loaded=true");
    NSLog(@"🧠 [GenerationBridge] context loaded=true");
    NSLog(@"🧠 [GenerationBridge] prompt length=%lu", (unsigned long) prompt.length);
    #endif

    const struct llama_vocab * vocab = llama_model_get_vocab(_model);
    if (vocab == nullptr) {
        _lastFailureReason = @"llama_model_get_vocab returned null.";
        return nil;
    }

    llama_memory_t memory = llama_get_memory(_context);
    if (memory != nullptr) {
        llama_memory_clear(memory, true);
    }

    std::string utf8 = std::string([prompt UTF8String] ?: "");
    if (utf8.empty()) {
        _lastFailureReason = @"Prompt is empty.";
        return nil;
    }

    #if DEBUG
    NSLog(@"🧠 [GenerationBridge] tokenization started");
    #endif
    int tokenCount = llama_tokenize(vocab, utf8.c_str(), (int) utf8.size(), nullptr, 0, true, false);
    if (tokenCount < 0) {
        tokenCount = -tokenCount;
    }
    #if DEBUG
    NSLog(@"🔢 Tokenization required count: %d", tokenCount);
    #endif
    if (tokenCount <= 0) {
        _lastFailureReason = @"Tokenization returned no tokens.";
        return nil;
    }

    std::vector<llama_token> promptTokens((size_t) tokenCount);
    int finalTokenCount = llama_tokenize(vocab, utf8.c_str(), (int) utf8.size(), promptTokens.data(), tokenCount, true, false);
    if (finalTokenCount < 0) {
        finalTokenCount = -finalTokenCount;
        promptTokens.resize((size_t) finalTokenCount);
        finalTokenCount = llama_tokenize(vocab, utf8.c_str(), (int) utf8.size(), promptTokens.data(), finalTokenCount, true, false);
    }
    if (finalTokenCount <= 0) {
        _lastFailureReason = @"Tokenization failed on second pass.";
        return nil;
    }
    promptTokens.resize((size_t) finalTokenCount);
    #if DEBUG
    NSLog(@"🔢 Prompt tokens final count: %d", finalTokenCount);
    NSLog(@"🧠 [GenerationBridge] batch init success");
    NSLog(@"🧠 [GenerationBridge] prompt decode started");
    #endif

    int promptDecodeResult = 0;
    const int batchLimit = _maxBatchTokens > 0 ? _maxBatchTokens : 256;
    int consumed = 0;
    while (consumed < finalTokenCount) {
        const int take = std::min(batchLimit, finalTokenCount - consumed);
        llama_batch promptBatch = llama_batch_get_one(promptTokens.data() + consumed, take);
        promptDecodeResult = llama_decode(_context, promptBatch);
        if (promptDecodeResult != 0) {
            break;
        }
        consumed += take;
    }
    #if DEBUG
    NSLog(@"🧠 [GenerationBridge] prompt decode return code=%d", promptDecodeResult);
    #endif
    if (promptDecodeResult != 0) {
        _lastFailureReason = [NSString stringWithFormat:@"Prompt decode failed with code %d.", promptDecodeResult];
        return nil;
    }

    const float * logits = llama_get_logits_ith(_context, finalTokenCount - 1);
    #if DEBUG
    NSLog(@"🧠 [GenerationBridge] logits available=%d", logits != nullptr);
    #endif
    if (logits == nullptr) {
        _lastFailureReason = @"Logits unavailable after prompt decode.";
        return nil;
    }

    llama_sampler * sampler = llama_sampler_init_greedy();
    #if DEBUG
    NSLog(@"🧠 [GenerationBridge] sampler created=%d", sampler != nullptr);
    #endif
    if (sampler == nullptr) {
        _lastFailureReason = @"Failed to create sampler.";
        return nil;
    }

    const int vocabSize = llama_vocab_n_tokens(vocab);
    const llama_token eosToken = llama_vocab_eos(vocab);
    std::string output;
    int generatedTokenCount = 0;
    bool reachedEOS = false;
    #if DEBUG
    NSLog(@"✅ Generation loop started");
    #endif

    const int safeMaxTokens = (int) MAX(1, maxTokens);
    for (int i = 0; i < safeMaxTokens; i++) {
        llama_token next = llama_sampler_sample(sampler, _context, -1);
        if (next == LLAMA_TOKEN_NULL) {
            _lastFailureReason = @"Sampler returned null token.";
            #if DEBUG
            NSLog(@"❌ [GenerationBridge] generation loop failure: null token");
            #endif
            break;
        }
        llama_sampler_accept(sampler, next);
        if (next == eosToken) {
            reachedEOS = true;
            break;
        }

        std::vector<char> piece(64);
        int nChars = llama_token_to_piece(vocab, next, piece.data(), (int) piece.size(), 0, true);
        if (nChars < 0) {
            piece.resize((size_t) -nChars);
            nChars = llama_token_to_piece(vocab, next, piece.data(), (int) piece.size(), 0, true);
        }
        #if DEBUG
        NSLog(@"🧩 Token piece length: %d", nChars);
        #endif
        if (nChars > 0) {
            output.append(piece.data(), (size_t) nChars);
        }

        llama_batch tokenBatch = llama_batch_get_one(&next, 1);
        int decodeResult = llama_decode(_context, tokenBatch);
        if (decodeResult != 0) {
            _lastFailureReason = [NSString stringWithFormat:@"Token decode failed with code %d.", decodeResult];
            #if DEBUG
            NSLog(@"❌ [GenerationBridge] generation loop failure: decode ret=%d", decodeResult);
            #endif
            break;
        }
        logits = llama_get_logits_ith(_context, 0);
        if (logits == nullptr) {
            _lastFailureReason = @"Logits unavailable during generation loop.";
            #if DEBUG
            NSLog(@"❌ [GenerationBridge] generation loop failure: logits null");
            #endif
            break;
        }
        (void) vocabSize;
        generatedTokenCount += 1;
    }

    llama_sampler_free(sampler);
    NSString * outputText = [[NSString alloc] initWithBytes:output.data() length:output.size() encoding:NSUTF8StringEncoding];
    NSString * cleaned = [outputText stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
    #if DEBUG
    NSLog(@"🔢 Generated tokens: %d", generatedTokenCount);
    NSLog(@"✅ Bridge output length: %lu", (unsigned long) cleaned.length);
    NSLog(@"🧠 [GenerationBridge] stop reason: %@", reachedEOS ? @"EOS reached" : @"max tokens reached or loop failure");
    #endif
    if (cleaned.length == 0) {
        _lastFailureReason = @"Generated output is empty.";
        return nil;
    }
    _lastFailureReason = @"";
    return cleaned;
#else
    (void) prompt;
    (void) maxTokens;
    (void) temperature;
    _lastFailureReason = @"llama.h not available at compile time.";
    return nil;
#endif
}

- (void)releaseModel {
#if NEUROLINE_HAS_LLAMA_CPP
    if (_context != nullptr) {
        llama_free(_context);
        _context = nullptr;
    }
    if (_model != nullptr) {
        llama_model_free(_model);
        _model = nullptr;
    }
#endif
}

- (BOOL)isLoaded {
#if NEUROLINE_HAS_LLAMA_CPP
    return _model != nullptr && _context != nullptr;
#else
    return NO;
#endif
}

- (NSString *)lastFailureReason {
    return _lastFailureReason ?: @"Unknown generation bridge error.";
}

- (void)dealloc {
    [self releaseModel];
#if NEUROLINE_HAS_LLAMA_CPP
    llama_backend_free();
#endif
}

@end
