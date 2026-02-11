//
//  mlx_stub.c
//  Hamster
//
//  Stub implementations for MLX functions.
//  Since we use llama.cpp backend, MLX is not needed.
//  These stubs satisfy the linker without requiring libMLXModelFFI.a
//

#include <stddef.h>
#include <stdint.h>

// MLX stub types
typedef void* mlx_model_t;

// MLX stubs - these are never called at runtime (we use llama.cpp backend)
int mlx_initialize(void) { return -1; }
int mlx_cache_read(void* a, const char* b) { return -1; }
int mlx_cache_write(void* a, const char* b) { return -1; }
const char* mlx_last_error_message(void) { return "MLX not available"; }
int mlx_model_eval(void* a, void* b, void* c, int d) { return -1; }
const char* mlx_model_get_config(void* a) { return NULL; }
void* mlx_model_load(const char* a, const char* b) { return NULL; }
void mlx_model_release(void* a) { }
