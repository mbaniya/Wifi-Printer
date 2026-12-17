package org.wifiprinter.mobile;
final class Brother {
    static { System.loadLibrary("wifiprinter"); }
    static native long open(String path);
    static native boolean page(long handle, byte[] data,int rows,int stride,int dpi,int paper,boolean economy);
    static native boolean gray(long handle,byte[] pixels,int width,int height,int paper,boolean apple,int total);
    static native boolean finish(long handle);
    static native void cancel(long handle);
}
