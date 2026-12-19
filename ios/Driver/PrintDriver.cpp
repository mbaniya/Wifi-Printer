// SPDX-License-Identifier: GPL-2.0-or-later
#include "PrintDriver.h"
#include "GrayRaster.h"
#include "PayloadValidation.h"
#include "brlaser/job.h"
#include <algorithm>
#include <cstdio>
#include <memory>
#include <new>
struct pc_job {
    FILE *file;
    std::unique_ptr<job> encoder;
    bool failed = false;
    int count = 0, total = 0, apple = 0;
    std::vector<payload::Page> pages;
};
pc_job *pc_job_create(const char *filename) {
    if (!filename) return nullptr;
    FILE *file = fopen(filename, "w+b");
    if (!file) return nullptr;
    try {
        auto h = std::make_unique<pc_job>();
        h->file = file;
        h->encoder = std::make_unique<job>(file, "Print-conf");
        return h.release();
    } catch (...) { fclose(file); return nullptr; }
}
int pc_job_add_page(pc_job *h, const uint8_t *raster, size_t length,
                    int rows, int row_bytes, int dpi, int paper, int toner_save) {
    if (!h || h->failed || h->count || h->pages.size()>=100 || paper < 0 || paper > 2 || !raster || rows <= 0 || rows > 10000 ||
        row_bytes <= 0 || row_bytes > 1200 ||
        (dpi != 300 && dpi != 600) || length != size_t(rows)*size_t(row_bytes)) return 0;
    try {
        page_params p{};
        p.num_copies = 1;
        p.resolution = dpi;
        p.economode = toner_save != 0;
        p.duplex = false;
        p.sourcetray = "AUTO";
        p.mediatype = "PLAIN";
        p.papersize = paper == 2 ? "A5" : paper == 1 ? "LETTER" : "A4";
        size_t offset = 0;
        h->encoder->encode_page(p, rows, row_bytes, [&](std::vector<uint8_t> &line) {
            if (offset + size_t(row_bytes) > length) return false;
            std::copy_n(raster + offset, row_bytes, line.begin());
            offset += size_t(row_bytes);
            return true;
        });
        h->failed = offset != length || ferror(h->file);
        if (!h->failed) h->pages.push_back({row_bytes, rows, dpi, paper, toner_save != 0});
        return !h->failed;
    } catch (...) { h->failed = true; return 0; }
}
int pc_job_finish(pc_job *h) {
    if (!h) return 0;
    bool ok = !h->failed && (h->encoder->pages() > 0 || (h->count > 0 && h->count == h->total));
    h->encoder.reset();
    if (fflush(h->file) || ferror(h->file)) ok = false;
    if (ok) {
        // Inspect emitted bytes, including rows, page boundaries and job termination.
        try {
            ok = fseek(h->file, 0, SEEK_SET) == 0 && (h->count ?
                payload::validateGray(h->file,h->pages,h->apple != 0) :
                payload::validateBrother(h->file,h->pages));
        } catch (...) { ok = false; }
    }
    if (fclose(h->file)) ok = false;
    delete h;
    return ok;
}
void pc_job_cancel(pc_job *h) {
    if (!h) return;
    h->encoder.reset();
    fclose(h->file);
    delete h;
}

int pc_job_gray(pc_job *h, const uint8_t *pixels, size_t length, int w,
                int height, int dpi, int paper, int apple, int total) {
    if (!h || h->failed || h->encoder->pages() || !pixels || w<1 || height<1 ||
        w>10000 || height>10000 || length!=size_t(w)*height || paper<0 || paper>2 ||
        (dpi!=300 && dpi!=600) || (apple!=0 && apple!=1) || total<1 || total>100 || h->count>=total ||
        (h->count && (total!=h->total || apple!=h->apple))) return 0;
    try {
        h->total=total; h->apple=apple;
        h->failed=!gray::write(h->file,pixels,w,height,dpi,paper,apple,h->count,total);
        ++h->count;
        if (!h->failed) h->pages.push_back({w, height, dpi, paper, false});
        return !h->failed;
    } catch (...) { h->failed=true; return 0; }
}
