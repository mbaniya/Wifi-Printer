package org.wifiprinter.mobile;
import java.io.*;
import java.nio.charset.StandardCharsets;
final class StandardRaster {
    static final int MAX_BYTES=48*1024*1024;
    private static final String E="\u001b";
    static void text(OutputStream o,String s)throws IOException{o.write(s.getBytes(StandardCharsets.US_ASCII));}
    private static void dimensions(int w,int h,int stride)throws IOException{
        if(w<1||w>10000||h<1||h>10000||stride!=(w+7)/8)throw new IOException("Invalid raster dimensions");
    }
    private static String header(int w,int h,int stride,int mode,JobOptions options)throws IOException{
        if(mode==3)return E+"E"+E+"&l"+options.pcl()+"A"+E+"&l0O"+E+"&l1X"+E+"*t300R"+E+"*r"+w+"S"+E+"*r"+h+"T"+E+"*b0M"+E+"*r1A";
        if(mode==4)return "%!PS-Adobe-3.0\n<< /PageSize ["+options.width()+" "+options.height()+"] /NumCopies 1 >> setpagedevice\n8 12 translate "+(w*72.0/300)+" "+(h*72.0/300)+" scale\n"+w+" "+h+" 1 ["+w+" 0 0 -"+h+" 0 "+h+"] { currentfile "+stride+" string readhexstring pop } image\n";
        throw new IOException("Unsupported raster language");
    }
    static void write(OutputStream o,byte[] bits,int w,int h,int stride,int mode,JobOptions options)throws IOException{
        dimensions(w,h,stride);
        if(bits==null||bits.length!=(long)stride*h)throw new IOException("Raster length does not match dimensions");
        text(o,header(w,h,stride,mode,options));
        if(mode==3){
            for(int y=0;y<h;y++){text(o,E+"*b"+stride+"W");o.write(bits,y*stride,stride);}
            text(o,E+"*rB\f"+E+"E");
        }else{
            byte[] hex="0123456789abcdef".getBytes(StandardCharsets.US_ASCII),line=new byte[stride*2+1];line[line.length-1]=10;
            for(int y=0;y<h;y++){for(int x=0;x<stride;x++){int v=(~bits[y*stride+x])&255;line[x*2]=hex[v>>4];line[x*2+1]=hex[v&15];}o.write(line);}
            text(o,"showpage\n");
        }
    }
    // Validate the exact generated page grammar before handing bytes to a transport.
    // These streams are app-generated only, never user-authored PCL/PS programs.
    static void validate(byte[] data,int w,int h,int stride,int mode,JobOptions options,int pages)throws IOException{
        dimensions(w,h,stride);
        if(data==null||data.length==0||data.length>MAX_BYTES||pages<1||pages>100)throw new IOException("Invalid raster job size");
        ByteArrayInputStream in=new ByteArrayInputStream(data);
        byte[] start=header(w,h,stride,mode,options).getBytes(StandardCharsets.US_ASCII);
        byte[] row=(E+"*b"+stride+"W").getBytes(StandardCharsets.US_ASCII);
        byte[] stop=(mode==3?E+"*rB\f"+E+"E":"showpage\n").getBytes(StandardCharsets.US_ASCII);
        for(int p=0;p<pages;p++){
            expect(in,start);
            for(int y=0;y<h;y++){
                if(mode==3){expect(in,row);if(in.skip(stride)!=stride)throw new IOException("Truncated raster row");}
                else{
                    for(int x=0;x<stride*2;x++){
                        int b=in.read();if(!((b>='0'&&b<='9')||(b>='a'&&b<='f')))throw new IOException("Invalid PostScript raster row");
                    }
                    if(in.read()!=10)throw new IOException("Invalid PostScript row terminator");
                }
            }
            expect(in,stop);
        }
        if(in.read()!=-1)throw new IOException("Unexpected trailing raster data or extra pages");
    }
    private static void expect(ByteArrayInputStream in,byte[] expected)throws IOException{
        for(byte b:expected)if(in.read()!=(b&255))throw new IOException("Invalid printer-ready payload");
    }
}
