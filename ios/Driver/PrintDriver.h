// SPDX-License-Identifier: GPL-2.0-or-later
#ifndef PRINT_DRIVER_H
#define PRINT_DRIVER_H
#include <stddef.h>
#include <stdint.h>
#ifdef __cplusplus
extern "C" {
#endif
typedef struct pc_job pc_job;
// Create a single multi-page Brother print stream in a local temporary file.
pc_job *pc_job_create(const char *filename);
// Raster is top-to-bottom, MSB-first, 1=black, 0=white. Width is in bytes.
int pc_job_add_page(pc_job *handle, const uint8_t *raster, size_t length,
                    int rows, int row_bytes, int dpi, int paper, int toner_save);
// Paper codes are A4=0, Letter=1, A5=2. Gray input is packed 8-bit white=255.
int pc_job_gray(pc_job *handle, const uint8_t *pixels, size_t length, int width,
                int height, int dpi, int paper, int apple, int total);
// Both finish and cancel consume the handle. Finish returns 1 on success.
int pc_job_finish(pc_job *handle);
void pc_job_cancel(pc_job *handle);
#ifdef __cplusplus
}
#endif
#endif
