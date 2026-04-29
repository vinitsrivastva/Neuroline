#import "LlamaCppEmbeddingBridge.h"
#include <string>
#include <vector>
#include <cstdarg>

#if __has_include(<llama/llama.h>)
#import <llama/llama.h>
#define NEUROLINE_HAS_LLAMA_CPP 1
#elif __has_include(<llama.h>)
#import <llama.h>
#define NEUROLINE_HAS_LLAMA_CPP 1
#else
#define NEUROLINE_HAS_LLAMA_CPP 0
#endif

@implementation LlamaCppEmbeddingBridge {
#if NEUROLINE_HAS_LLAMA_CPP
    struct llama_model * _model;
    struct llama_context * _context;
#endif
    NSInteger _embeddingDimensions;
    NSString * _lastFailureReason;
}

#if NEUROLINE_HAS_LLAMA_CPP
static void neuroline_llama_log_callback(enum ggml_log_level level, const char * text, void * user_data) {
    (void) user_data;
#if DEBUG
    if (text != nullptr && level <= GGML_LOG_LEVEL_WARN) {
        NSLog(@"llama.cpp: %s", text);
    }
#else
    (void) level;
    (void) text;
#endif
}
#endif

- (instancetype)init {
    self = [super init];
    if (self) {
        _embeddingDimensions = 0;
        _lastFailureReason = @"Not initialized.";
#if NEUROLINE_HAS_LLAMA_CPP
        _model = nullptr;
        _context = nullptr;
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

    if (_model != nullptr || _context != nullptr) {
        [self releaseModel];
    }

    llama_backend_init();
    llama_log_set(neuroline_llama_log_callback, nullptr);
    #if DEBUG
    NSLog(@"✅ llama.cpp backend initialized");
    #endif

    struct llama_model_params modelParams = llama_model_default_params();
    modelParams.use_mmap = true;
    modelParams.use_mlock = false;

    _model = llama_model_load_from_file(modelPath.UTF8String, modelParams);
    if (_model == nullptr) {
        _lastFailureReason = @"llama_model_load_from_file returned null.";
        return NO;
    }
    #if DEBUG
    NSLog(@"✅ llama model loaded");
    #endif

    struct llama_context_params contextParams = llama_context_default_params();
    contextParams.embeddings = true;
    contextParams.n_ctx = 512;
    contextParams.n_batch = 512;
    contextParams.n_threads = 2;

    _context = llama_init_from_model(_model, contextParams);
    if (_context == nullptr) {
        llama_model_free(_model);
        _model = nullptr;
        _lastFailureReason = @"llama_init_from_model returned null context.";
        return NO;
    }
    llama_set_embeddings(_context, true);
    if (llama_model_has_encoder(_model) && !llama_model_has_decoder(_model)) {
        llama_set_causal_attn(_context, false);
    }
    #if DEBUG
    NSLog(@"✅ llama context created with embeddings enabled");
    #endif

    _embeddingDimensions = (NSInteger) llama_n_embd(_model);
    _lastFailureReason = @"";
    return YES;
#else
    (void) modelPath;
    _lastFailureReason = @"llama.h not available at compile time.";
    return NO;
#endif
}

- (NSData *)embedText:(NSString *)text {
#if NEUROLINE_HAS_LLAMA_CPP
    if (_model == nullptr || _context == nullptr) {
        _lastFailureReason = @"Model/context not ready for embedding.";
        return nil;
    }

    std::string utf8 = std::string([text UTF8String] ?: "");
    if (utf8.empty()) {
        return nil;
    }

    const int maxTokens = 512;
    std::vector<llama_token> tokens(maxTokens);
    const struct llama_vocab * vocab = llama_model_get_vocab(_model);
    if (vocab == nullptr) {
        _lastFailureReason = @"llama_model_get_vocab returned null.";
        return nil;
    }
    int nTokens = llama_tokenize(vocab, utf8.c_str(), (int) utf8.size(), tokens.data(), maxTokens, true, false);
    if (nTokens <= 0) {
        _lastFailureReason = @"Tokenization returned zero tokens.";
        return nil;
    }
    tokens.resize((size_t) nTokens);
    #if DEBUG
    NSLog(@"🔢 Llama input token count: %d", nTokens);
    #endif

    struct llama_batch batch = llama_batch_get_one(tokens.data(), nTokens);

    const bool hasEncoder = llama_model_has_encoder(_model);
    const bool hasDecoder = llama_model_has_decoder(_model);
    #if DEBUG
    NSLog(@"🧠 llama model capabilities: encoder=%d decoder=%d", hasEncoder, hasDecoder);
    #endif

    const int encodeResult = llama_encode(_context, batch);
    if (encodeResult != 0) {
        _lastFailureReason = [NSString stringWithFormat:@"llama_encode failed with code %d.", encodeResult];
        return nil;
    }

    const float * embedding = llama_get_embeddings_seq(_context, 0);
    if (embedding == nullptr) {
        embedding = llama_get_embeddings_ith(_context, -1);
    }
    if (embedding == nullptr) {
        _lastFailureReason = @"llama_get_embeddings_seq and llama_get_embeddings_ith both returned null.";
        return nil;
    }

    if (_embeddingDimensions <= 0) {
        _embeddingDimensions = (NSInteger) llama_n_embd(_model);
    }
    if (_embeddingDimensions <= 0) {
        _lastFailureReason = @"Model embedding dimensions resolved to zero.";
        return nil;
    }

    const NSUInteger byteCount = (NSUInteger) _embeddingDimensions * sizeof(float);
    #if DEBUG
    NSLog(@"📐 Raw embedding vector count: %ld", (long) _embeddingDimensions);
    if (_embeddingDimensions >= 3) {
        NSLog(@"🧪 Embedding sample: %.6f, %.6f, %.6f", embedding[0], embedding[1], embedding[2]);
    }
    #endif
    return [NSData dataWithBytes:embedding length:byteCount];
#else
    (void) text;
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
    _embeddingDimensions = 0;
}

- (NSInteger)embeddingDimensions {
    return _embeddingDimensions;
}

- (BOOL)isModelReady {
#if NEUROLINE_HAS_LLAMA_CPP
    return _model != nullptr && _context != nullptr;
#else
    return NO;
#endif
}

- (NSString *)lastFailureReason {
    return _lastFailureReason ?: @"Unknown llama bridge error.";
}

- (void)dealloc {
    [self releaseModel];
#if NEUROLINE_HAS_LLAMA_CPP
    llama_backend_free();
#endif
}

@end
