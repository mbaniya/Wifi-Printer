// SPDX-License-Identifier: GPL-2.0-or-later
#include "../ios/Driver/PrintDriver.h"
#include "../ios/Driver/PayloadValidation.h"
#include <cassert>
#include <algorithm>
#include <fstream>
#include <iterator>
#include <vector>
#include <string>
using payload::Page;
using Bytes=std::vector<uint8_t>;
static Bytes load(const char* file) {
    std::ifstream in(file,std::ios::binary); assert(in.good());
    return Bytes(std::istreambuf_iterator<char>(in),{});
}
static bool check(const Bytes& data, bool gray, bool apple, const std::vector<Page>& pages) {
    FILE* temp=tmpfile(); assert(temp);
    assert(fwrite(data.data(),1,data.size(),temp)==data.size()); rewind(temp);
    bool valid=gray ? payload::validateGray(temp,pages,apple) : payload::validateBrother(temp,pages);
    fclose(temp); return valid;
}
static size_t find(const Bytes& data,const std::string& marker) {
    auto p=std::search(data.begin(),data.end(),marker.begin(),marker.end());assert(p!=data.end());return size_t(p-data.begin());
}
int main(int argc, char** argv) {
    assert(argc==2);const char* file=argv[1];
    auto handle=pc_job_create(file);assert(handle);
    assert(!pc_job_finish(handle)); // empty job
    Bytes bits={0,255,0xa5,255,0,0x5a};
    handle=pc_job_create(file);assert(handle);
    assert(!pc_job_add_page(handle,bits.data(),bits.size()-1,2,3,300,0,0));
    assert(pc_job_add_page(handle,bits.data(),bits.size(),2,3,300,0,0));
    assert(pc_job_add_page(handle,bits.data(),bits.size(),2,3,300,0,0));
    assert(pc_job_finish(handle));
    auto job=load(file);
    std::vector<Page> mono(2,{3,2,300,0,false});
    assert(check(job,false,false,mono));
    assert(!check(job,false,false,{mono.front()})); // extra page
    auto wrong=mono;wrong[0].height=3;assert(!check(job,false,false,wrong));
    wrong=mono;wrong[0].width=2;assert(!check(job,false,false,wrong));
    auto damaged=job;damaged.pop_back();assert(!check(damaged,false,false,mono));
    damaged=job;damaged.push_back(0);assert(!check(damaged,false,false,mono));
    damaged=job;size_t copy=find(damaged,"\033&l1X");damaged[copy+3]='9';assert(!check(damaged,false,false,mono));
    damaged=job;size_t band=find(damaged,"\033*b1030m");damaged[band+8]='0';assert(!check(damaged,false,false,mono));
    std::puts("PASS Brother preflight: two pages, wrong shape/count/copies, malformed block, truncated end, trailing bytes, empty rejected");
    // Gray fixture has both repeating and literal runs, as well as two pages.
    Bytes pixels={0,0,255,0xA5,255,0,0,255};
    std::vector<Page> gray(2,{4,2,300,0,false});
    for (bool apple:{false,true}) {
        handle=pc_job_create(file);assert(handle);
        assert(!pc_job_gray(handle,pixels.data(),pixels.size()-1,4,2,300,0,apple,2));
        assert(pc_job_gray(handle,pixels.data(),pixels.size(),4,2,300,0,apple,2));
        assert(!pc_job_finish(handle)); // declared two pages, only one written
        handle=pc_job_create(file);assert(handle);
        assert(pc_job_gray(handle,pixels.data(),pixels.size(),4,2,300,0,apple,2));
        assert(!pc_job_gray(handle,pixels.data(),pixels.size(),4,2,300,0,!apple,2));
        assert(pc_job_gray(handle,pixels.data(),pixels.size(),4,2,300,0,apple,2));
        assert(!pc_job_gray(handle,pixels.data(),pixels.size(),4,2,300,0,apple,2));
        assert(pc_job_finish(handle));
        job=load(file);
        assert(check(job,true,apple,gray));
        assert(!check(job,true,!apple,gray)); // MIME/format swap
        assert(!check(job,true,apple,{gray.front()}));
        wrong=gray;wrong[0].width=3;assert(!check(job,true,apple,wrong));
        damaged=job;damaged.pop_back();assert(!check(damaged,true,apple,gray));
        damaged=job;damaged.push_back(0);assert(!check(damaged,true,apple,gray));
        damaged=job;damaged[apple?12+16+3:4+376+3]=9;assert(!check(damaged,true,apple,gray));
        damaged=job;damaged[apple?12+32:4+1796]=255;assert(!check(damaged,true,apple,gray));
        damaged=job;damaged[(apple?12+32:4+1796)+1]=127;assert(!check(damaged,true,apple,gray));
        damaged=job;damaged[0]='B';assert(!check(damaged,true,apple,gray));
        std::printf("PASS %s preflight: two pages; count, MIME, dimensions, row/run overrun, truncated/trailing/magic and partial job rejected\n",apple?"URF":"PWG");
    }
    handle=pc_job_create(file);assert(handle);
    for(int i=0;i<100;++i)assert(pc_job_add_page(handle,bits.data(),bits.size(),2,3,300,0,0));
    assert(!pc_job_add_page(handle,bits.data(),bits.size(),2,3,300,0,0));
    assert(pc_job_finish(handle));
    assert(check(load(file),false,false,std::vector<Page>(100,mono.front())));
    std::puts("PASS Brother 100-page boundary; page 101 rejected");
}
