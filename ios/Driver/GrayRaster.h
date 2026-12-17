// SPDX-License-Identifier: GPL-2.0-or-later
// PWG Raster and Apple Raster (URF), 8-bit sGray, simplex.
#pragma once
#include <cstdio>
#include <cstring>
#include <cstdint>
#include <vector>
#include <algorithm>
namespace gray {
inline void put(uint8_t *p, uint32_t v) {
    for (int i=3; i>=0; --i) { p[i]=v & 255; v >>= 8; }
}
inline void row(std::vector<uint8_t>& line, const uint8_t* p, int width) {
    int x=0;
    while (x<width) {
        int start=x++;
        if (x<width && p[x]==p[start]) {
            while (x<width && x-start<128 && p[x]==p[start]) ++x;
            line.push_back(x-start-1);
            line.push_back(p[start]);
        } else {
            while (x<width && x-start<128 && (x+1==width || p[x]!=p[x+1])) ++x;
            line.push_back(x-start==1 ? 0 : 257-(x-start));
            line.insert(line.end(),p+start,p+x);
        }
    }
}
inline bool write(FILE* f, const uint8_t* pixels, int w, int h, int dpi, int paper,
                  bool apple, int index, int total) {
    if (!index) {
        uint8_t magic[12] = {'U','N','I','R','A','S','T',0};
        put(magic+8,total);
        if (apple) fwrite(magic,1,12,f);
        else fwrite("RaS2",1,4,f);
    }
    if (apple) {
        uint8_t header[32]={8,0,1};
        put(header+12,w); put(header+16,h); put(header+20,dpi);
        fwrite(header,1,sizeof header,f);
    } else {
        static const char* const media[]={"iso_a4_210x297mm","na_letter_8.5x11in","iso_a5_148x210mm"};
        const int pw[]={595,612,419}, ph[]={841,792,595};
        uint8_t head[1796]={};
        memcpy(head,"PwgRaster",9);
        put(head+276,dpi); put(head+280,dpi);
        put(head+292,pw[paper]); put(head+296,ph[paper]);
        put(head+340,1); put(head+352,pw[paper]); put(head+356,ph[paper]);
        put(head+372,w); put(head+376,h); put(head+384,8); put(head+388,8);
        put(head+392,w); put(head+400,18); put(head+420,1);
        put(head+452,total); put(head+456,1); put(head+460,1);
        put(head+472,w); put(head+476,h); put(head+480,0xffffff);
        memcpy(head+1732,media[paper],strlen(media[paper]));
        fwrite(head,1,sizeof head,f);
    }
    std::vector<uint8_t> line;
    for (int y=0; y<h;) {
        auto p=pixels+y*w;
        int count=1;
        while (count<256 && y+count<h && !memcmp(p,p+count*w,w)) ++count;
        line.clear(); line.push_back(count-1); row(line,p,w);
        if (fwrite(line.data(),1,line.size(),f)!=line.size()) return false;
        y+=count;
    }
    return !ferror(f);
}
}
