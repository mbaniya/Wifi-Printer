// SPDX-License-Identifier: GPL-2.0-or-later
#include "../ios/Driver/PrintDriver.h"
#include <cassert>
#include <vector>
int main(int argc,char**argv) {
    assert(argc == 2);
    const int rows=103, stride=312;
    std::vector<uint8_t> bytes(rows*stride);
    for (int r=0;r<rows;++r) for (int c=0;c<stride;++c) {
        bytes[r*stride+c] = r==7 ? 0 : uint8_t((r*17+c*3)%256);
    }
    // Ensure decoder's maximum line size equals our expected stride.
    bytes[stride-1]=255;
    auto h=pc_job_create(argv[1]); assert(h);
    assert(!pc_job_add_page(h,bytes.data(),1,rows,stride,300,0,0));
    assert(pc_job_add_page(h,bytes.data(),bytes.size(),rows,stride,300,0,0));
    assert(pc_job_add_page(h,bytes.data(),bytes.size(),rows,stride,300,0,0));
    assert(pc_job_finish(h));
}
