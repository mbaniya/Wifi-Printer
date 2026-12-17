package org.wifiprinter.mobile;
import java.io.*;
import java.nio.charset.StandardCharsets;
final class StandardRaster {
    static void text(OutputStream o,String s)throws IOException{o.write(s.getBytes(StandardCharsets.US_ASCII));}
    static void write(OutputStream o,byte[] bits,int w,int h,int stride,int mode,JobOptions options)throws IOException{
        if(mode==3){
            String e="\u001b";
            text(o,e+"E"+e+"&l"+options.pcl()+"A"+e+"&l0O"+e+"*t300R"+e+"*r"+w+"S"+e+"*r"+h+"T"+e+"*b0M"+e+"*r1A");
            for(int y=0;y<h;y++){text(o,e+"*b"+stride+"W");o.write(bits,y*stride,stride);}
            text(o,e+"*rB\f"+e+"E");
        }else if(mode==4){
            text(o,"%!PS-Adobe-3.0\n<< /PageSize ["+options.width()+" "+options.height()+"] >> setpagedevice\n8 12 translate "+(w*72.0/300)+" "+(h*72.0/300)+" scale\n"+w+" "+h+" 1 ["+w+" 0 0 -"+h+" 0 "+h+"] { currentfile "+stride+" string readhexstring pop } image\n");
            byte[] hex="0123456789abcdef".getBytes(StandardCharsets.US_ASCII),line=new byte[stride*2+1];line[line.length-1]=10;
            for(int y=0;y<h;y++){for(int x=0;x<stride;x++){int v=(~bits[y*stride+x])&255;line[x*2]=hex[v>>4];line[x*2+1]=hex[v&15];}o.write(line);}
            text(o,"showpage\n");
        }else throw new IOException("Unsupported raster language");
    }
}
