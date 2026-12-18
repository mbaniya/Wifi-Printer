package org.wifiprinter.mobile;
import java.io.*;
import java.nio.charset.StandardCharsets;
import java.util.*;
public final class StandardRasterTest {
    interface Test { void run() throws IOException; }
    static void reject(Test t)throws Exception{try{t.run();throw new AssertionError("Invalid payload accepted");}catch(IOException expected){}}
    static byte[] encode(int mode,byte[] bits,JobOptions options)throws IOException{
        ByteArrayOutputStream out=new ByteArrayOutputStream();
        StandardRaster.write(out,bits,24,2,3,mode,options);return out.toByteArray();
    }
    public static void main(String[] args)throws Exception{
        JobOptions options=new JobOptions(0,100,false,false,0,0);
        byte[] bits={0,(byte)255,(byte)0xa5,(byte)255,0,0x5a};
        String e="\u001b";
        ByteArrayOutputStream pcl=new ByteArrayOutputStream();
        pcl.write((e+"E"+e+"&l26A"+e+"&l0O"+e+"&l1X"+e+"*t300R"+e+"*r24S"+e+"*r2T"+e+"*b0M"+e+"*r1A"+e+"*b3W").getBytes(StandardCharsets.US_ASCII));
        pcl.write(bits,0,3);pcl.write((e+"*b3W").getBytes(StandardCharsets.US_ASCII));pcl.write(bits,3,3);pcl.write((e+"*rB\f"+e+"E").getBytes(StandardCharsets.US_ASCII));
        String ps="%!PS-Adobe-3.0\n<< /PageSize [595 842] /NumCopies 1 >> setpagedevice\n8 12 translate 5.76 0.48 scale\n24 2 1 [24 0 0 -2 0 2] { currentfile 3 string readhexstring pop } image\nff005a\n00ffa5\nshowpage\n";
        assert Arrays.equals(encode(3,bits,options),pcl.toByteArray());
        assert Arrays.equals(encode(4,bits,options),ps.getBytes(StandardCharsets.US_ASCII));
        for(int m:new int[]{3,4}){
            final byte[] one=encode(m,bits,options);ByteArrayOutputStream output=new ByteArrayOutputStream();output.write(one);output.write(one);final byte[] two=output.toByteArray();
            StandardRaster.validate(two,24,2,3,m,options,2);
            reject(()->StandardRaster.validate(two,24,2,3,m,options,1));
            reject(()->StandardRaster.validate(one,24,2,3,m,options,2));
            reject(()->StandardRaster.validate(Arrays.copyOf(two,two.length-1),24,2,3,m,options,2));
            reject(()->StandardRaster.validate(Arrays.copyOf(two,two.length+1),24,2,3,m,options,2));
            reject(()->StandardRaster.validate(two,25,2,4,m,options,2));
            reject(()->StandardRaster.validate(two,24,2,3,m==3?4:3,options,2));
            reject(()->StandardRaster.validate(two,24,2,3,m,options,101));
            reject(()->StandardRaster.write(output,new byte[5],24,2,3,m,options));
        }
        System.out.println("PASS PCL/PS common synthetic payload bytes, copy count, dimensions, polarity, terminators and malformed jobs (Android pure Java)");
    }
}
