package org.wifiprinter.mobile;

import java.io.*;

/** Account for ZIP entry headers, compressed bytes and the central directory before buffering them. */
final class BatchLimits {
    static final int INPUT=32*1024*1024, OUTPUT=48*1024*1024;
    static void checkCount(int count)throws IOException {
        if(count<1||count>10)throw new IOException("Choose 1–10 files.");
    }
    static int remaining(int used)throws IOException {
        if(used<0||used>=INPUT)throw new IOException("Combined input exceeds 32 MB.");
        return INPUT-used;
    }
    static OutputStream bounded(OutputStream target,int limit){
        if(limit<0)throw new IllegalArgumentException();
        return new FilterOutputStream(target){
            int left=limit;
            private void check(int size)throws IOException{
                if(size<0||size>left)throw new IOException("Batch output limit exceeded.");
            }
            @Override public void write(int b)throws IOException{check(1);out.write(b);left--;}
            @Override public void write(byte[] b,int off,int len)throws IOException{
                check(len);out.write(b,off,len);left-=len;
            }
        };
    }
}
