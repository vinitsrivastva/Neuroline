#import "LlamaCppGenerationBridge.h"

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
    _model = llama_model_load_from_file(modelPath.UTF8String, modelParams);
    if (_model == nullptr) {
        _lastFailureReason = @"llama_model_load_from_file returned null.";
        return NO;
    }
    struct llama_context_params contextParams = llama_context_default_params();
    contextParams.n_ctx = 2048;
    contextParams.n_batch = 256;
    contextParams.n_threads = 2;
    _context = llama_init_from_model(_model, contextParams);
    if (_context == nullptr) {
        _lastFailureReason = @"llama_init_from_model returned null context.";
        llama_model_free(_model);
        _model = nullptr;
        return NO;
    }
    _lastFailureReason = @"";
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
    (void) maxTokens;
    (void) temperature;
    if (_model == nullptr || _context == nullptr) {
        _lastFailureReason = @"Model not loaded.";
        return nil;
    }
    // NOTE: Generation token loop will be integrated here with llama_decode sampling.
    // Return nil for now so Swift can use safe fallback behavior.
    (void) prompt;
    _lastFailureReason = @"Generation bridge not fully implemented yet.";
    return nil;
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
