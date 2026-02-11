//
//  rwkv_mobile.h
//  RWKV Mobile C API
//
//  C API for RWKV mobile inference library
//

#ifndef RWKV_MOBILE_H
#define RWKV_MOBILE_H

#include <stdint.h>
#include <stdbool.h>

#ifdef __cplusplus
extern "C" {
#endif

// Log levels
#define RWKV_LOG_LEVEL_DEBUG 0
#define RWKV_LOG_LEVEL_INFO 1
#define RWKV_LOG_LEVEL_WARNING 2
#define RWKV_LOG_LEVEL_ERROR 3

// Opaque runtime handle
typedef void* rwkvmobile_runtime_t;

// Sampler parameters
typedef struct {
    float temperature;
    int32_t top_k;
    float top_p;
} sampler_params;

// Penalty parameters
typedef struct {
    float presence_penalty;
    float frequency_penalty;
    float penalty_decay;
} penalty_params;

// Response buffer
typedef struct {
    char* content;
    int32_t length;
    int32_t eos_found;
} response_buffer_t;

// Runtime management
rwkvmobile_runtime_t rwkvmobile_runtime_init(void);
void rwkvmobile_runtime_release(rwkvmobile_runtime_t runtime);
void rwkvmobile_set_loglevel(int32_t level);

// Model management
int32_t rwkvmobile_runtime_load_model(rwkvmobile_runtime_t runtime, 
                                      const char* model_path,
                                      const char* backend,
                                      const char* vocab_path);
int32_t rwkvmobile_runtime_release_model(rwkvmobile_runtime_t runtime, int32_t model_id);

// Inference parameters
int32_t rwkvmobile_runtime_set_sampler_params(rwkvmobile_runtime_t runtime,
                                               int32_t model_id,
                                               sampler_params params);
int32_t rwkvmobile_runtime_set_penalty_params(rwkvmobile_runtime_t runtime,
                                               int32_t model_id,
                                               penalty_params params);

// Text generation
int32_t rwkvmobile_runtime_gen_completion_async(rwkvmobile_runtime_t runtime,
                                                 int32_t model_id,
                                                 const char* prompt,
                                                 int32_t max_tokens,
                                                 int32_t stop_code,
                                                 void* callback);

int32_t rwkvmobile_runtime_is_generating(rwkvmobile_runtime_t runtime, int32_t model_id);
int32_t rwkvmobile_runtime_stop_generation(rwkvmobile_runtime_t runtime, int32_t model_id);

// Get response buffer
response_buffer_t rwkvmobile_runtime_get_response_buffer_content(rwkvmobile_runtime_t runtime,
                                                                  int32_t model_id);
void rwkvmobile_runtime_free_response_buffer(response_buffer_t buffer);

// Top-K predictions for single token
char** rwkvmobile_runtime_gen_completion_singletoken_topk(rwkvmobile_runtime_t runtime,
                                                           int32_t model_id,
                                                           const char* prompt,
                                                           int32_t top_k);

// State management
int32_t rwkvmobile_runtime_clear_state(rwkvmobile_runtime_t runtime, int32_t model_id);

// Performance metrics
float rwkvmobile_runtime_get_avg_decode_speed(rwkvmobile_runtime_t runtime, int32_t model_id);
float rwkvmobile_runtime_get_avg_prefill_speed(rwkvmobile_runtime_t runtime, int32_t model_id);

#ifdef __cplusplus
}
#endif

#endif // RWKV_MOBILE_H
