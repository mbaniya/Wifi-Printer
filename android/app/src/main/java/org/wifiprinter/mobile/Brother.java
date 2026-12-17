package org.wifiprinter.mobile;
final class Brother {
    static { System.loadLibrary("wifiprinter"); }
    static native long open(String path);
    static native boolean page(long handle, byte[] data,int rows,int stride,int dpi,boolean letter);
    static native boolean finish(long handle);
    static native void cancel(long handle);
}
