package org.wifiprinter.mobile;
import java.io.*;
import java.util.zip.*;
public class BatchLimitsTest {
    interface Checked {void run()throws IOException;}
    static void rejected(Checked task)throws Exception{
        try{task.run();throw new AssertionError("Accepted invalid batch");}catch(IOException expected){}
    }
    public static void main(String[] args)throws Exception{
        BatchLimits.checkCount(1);BatchLimits.checkCount(10);
        rejected(()->BatchLimits.checkCount(0));rejected(()->BatchLimits.checkCount(11));
        assert BatchLimits.remaining(0)==33554432;
        assert BatchLimits.remaining(33554431)==1;
        rejected(()->BatchLimits.remaining(33554432));rejected(()->BatchLimits.remaining(-1));
        ByteArrayOutputStream bytes=new ByteArrayOutputStream();
        OutputStream out=BatchLimits.bounded(bytes,3);
        out.write(1);out.write(new byte[]{2,3});
        rejected(()->out.write(4));rejected(()->out.write(new byte[2]));
        assert bytes.size()==3;
        bytes.reset();
        rejected(()->{try(ZipOutputStream zip=new ZipOutputStream(BatchLimits.bounded(bytes,64))){
            zip.putNextEntry(new ZipEntry("Page.jpg"));zip.write(42);zip.closeEntry();
        }});
        assert bytes.size()<=64;
        assert BatchLimits.OUTPUT==50331648;
        System.out.println("PASS batch count, input boundaries, output bounds and ZIP overhead");
    }
}
