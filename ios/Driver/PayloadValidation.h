// SPDX-License-Identifier: GPL-2.0-or-later
// Preflight the exact streams emitted by the bundled encoder, not arbitrary
// third-party printer language programs. No bytes are sent if this check fails.
#pragma once
#include <array>
#include <cstdio>
#include <cstdint>
#include <cstring>
#include <string>
#include <vector>

namespace payload {
constexpr size_t maxBytes = 48u * 1024u * 1024u;
struct Page { int width, height, dpi, paper; bool economy; };
class Reader {
    FILE* file;
    size_t pos = 0;
public:
    explicit Reader(FILE* f) : file(f) {}
    size_t offset() const { return pos; }
    int byte() {
        if (pos >= maxBytes) return -1;
        int b = std::getc(file);
        if (b != EOF) ++pos;
        return b;
    }
    bool expect(const std::string& s) {
        for (unsigned char b : s) if (byte() != b) return false;
        return true;
    }
    bool read(uint8_t* dst, size_t n) {
        if (n > maxBytes - pos) return false;
        size_t actual = std::fread(dst, 1, n, file); pos += actual;
        return actual == n;
    }
    bool skip(size_t n) {
        std::array<uint8_t,128> buf{};
        while (n) { size_t chunk = n > buf.size() ? buf.size() : n;
            if (!read(buf.data(), chunk)) return false;
            n -= chunk;
        }
        return true;
    }
    bool end() { return std::getc(file) == EOF && !std::ferror(file); }
};
inline uint32_t be32(const uint8_t* p) {
    return (uint32_t(p[0])<<24)|(uint32_t(p[1])<<16)|(uint32_t(p[2])<<8)|uint32_t(p[3]);
}
inline bool overflow(Reader& r, int& v, int limit) {
    int next;
    do {
        next = r.byte();
        if (next < 0 || next > limit-v) return false;
        v += next;
    } while (next == 255);
    return true;
}
inline bool brotherLine(Reader& r, int stride, bool first) {
    int edits = r.byte();
    if (edits < 0) return false;
    if (edits == 255) return true; // all-white row
    if (first && edits != 1) return false; // band begins with independent row
    int x = 0;
    for (int i=0; i<edits; ++i) {
        int cmd = r.byte();
        if (cmd < 0) return false;
        bool repeat = cmd & 128;
        int offset = repeat ? (cmd>>5)&3 : (cmd>>3)&15;
        int count = repeat ? cmd&31 : cmd&7;
        if (offset == (repeat ? 3 : 15) && !overflow(r,offset,stride-x)) return false;
        if (count == (repeat ? 31 : 7) && !overflow(r,count,stride-x-offset)) return false;
        count += repeat ? 2 : 1;
        if (offset+count > stride-x || (first && (offset != 0 || repeat || count != stride))) return false;
        if (!r.skip(repeat ? 1 : size_t(count))) return false;
        x += offset+count;
    }
    return true;
}
inline bool brotherHeader(Reader& r, const Page& p) {
    if (p.paper < 0 || p.paper > 2 || (p.dpi != 300 && p.dpi != 600)) return false;
    const char* papers[] = {"A4", "LETTER", "A5"};
    std::string text = "\033%-12345X@PJL\n@PJL SET RAS1200MODE = FALSE\n@PJL SET RESOLUTION = ";
    text += std::to_string(p.dpi);
    text += "\n@PJL SET ECONOMODE = "; text += p.economy ? "ON" : "OFF";
    text += "\n@PJL SET SOURCETRAY = AUTO\n@PJL SET MEDIATYPE = PLAIN\n@PJL SET PAPER = "; text += papers[p.paper];
    text += "\n@PJL SET PAGEPROTECT = AUTO\n@PJL SET ORIENTATION = PORTRAIT\n@PJL ENTER LANGUAGE = PCL\n\033E\033&l1X";
    return r.expect(text);
}
inline bool validateBrother(FILE* file, const std::vector<Page>& pages) {
    if (!file || pages.empty() || pages.size()>100) return false;
    Reader r(file);
    if (!r.expect(std::string(128,'\0')) || !r.expect("\033%-12345X@PJL\n@PJL JOB NAME=\"Print-conf\"\n")) return false;
    Page previous{};
    for (auto p : pages) {
        if (p.width<1 || p.width>1200 || p.height<1 || p.height>10000) return false;
        if (p.paper != previous.paper || p.dpi != previous.dpi || p.economy != previous.economy) {
            if (!brotherHeader(r,p)) return false;
        }
        previous=p;
        if (!r.expect("\033*b1030m")) return false;
        int rows=0;
        while (true) {
            int ch=r.byte(), length=0, digits=0;
            while (ch>='0' && ch<='9' && digits<5) { length=length*10+ch-'0'; ++digits; ch=r.byte(); }
            if (!digits) return false;
            if (ch=='M') {
                if (length!=1030 || rows!=p.height || r.byte()!='\f') return false;
                break;
            }
            if (ch!='w' || length<3 || length>16351) return false;
            size_t end=r.offset()+size_t(length);
            int high=r.byte(), count=r.byte();
            if (high!=0 || count<1 || count>64 || count>p.height-rows) return false;
            for (int i=0; i<count; ++i) {
                if (!brotherLine(r,p.width,i==0) || r.offset()>end) return false;
            }
            if (r.offset()!=end) return false;
            rows+=count;
        }
    }
    return r.expect("\033%-12345X@PJL\n@PJL EOJ NAME=\"Print-conf\"\n\033%-12345X\n") && r.end();
}
inline bool grayRows(Reader& r, int width, int height) {
    for (int y=0; y<height;) {
        int repeat=r.byte();
        if (repeat<0 || repeat+1>height-y) return false;
        for (int x=0; x<width;) {
            int control=r.byte();
            if (control<0 || control==128) return false; // encoder never emits PackBits no-op
            int count=control<=127 ? control+1 : 257-control;
            if (count>width-x || !r.skip(control<=127 ? 1 : size_t(count))) return false;
            x+=count;
        }
        y+=repeat+1;
    }
    return true;
}
inline bool validateGray(FILE* file, const std::vector<Page>& pages, bool apple) {
    if (!file || pages.empty() || pages.size()>100) return false;
    Reader r(file);
    if (apple) {
        uint8_t count[4];
        if (!r.expect(std::string("UNIRAST\0",8)) || !r.read(count,4) || be32(count)!=pages.size()) return false;
    } else if (!r.expect("RaS2")) return false;
    for (auto p : pages) {
        if (p.width<1 || p.width>10000 || p.height<1 || p.height>10000 || p.paper<0 || p.paper>2 || (p.dpi!=300&&p.dpi!=600)) return false;
        if (apple) {
            uint8_t h[32];
            if (!r.read(h,sizeof h) || h[0]!=8 || h[1]!=0 || h[2]!=1 || h[3]!=0 ||
                be32(h+12)!=uint32_t(p.width) || be32(h+16)!=uint32_t(p.height) || be32(h+20)!=uint32_t(p.dpi)) return false;
        } else {
            uint8_t h[1796];
            if (!r.read(h,sizeof h) || std::memcmp(h,"PwgRaster",9)!=0) return false;
            auto has=[&](int at,int value){return be32(h+at)==uint32_t(value);};
            const int pw[]={595,612,419}, ph[]={841,792,595};
            const char* media[]={"iso_a4_210x297mm","na_letter_8.5x11in","iso_a5_148x210mm"};
            if (std::memcmp(h+1732,media[p.paper],std::strlen(media[p.paper])+1)!=0 ||
                !has(276,p.dpi)||!has(280,p.dpi)||!has(292,pw[p.paper])||!has(296,ph[p.paper])||
                !has(352,pw[p.paper])||!has(356,ph[p.paper])||!has(340,1)||!has(372,p.width)||!has(376,p.height)||
                !has(384,8)||!has(388,8)||!has(392,p.width)||!has(400,18)||!has(420,1)||!has(452,int(pages.size()))||
                !has(472,p.width)||!has(476,p.height)) return false;
        }
        if (!grayRows(r,p.width,p.height)) return false;
    }
    return r.end();
}
}
