package org.wifiprinter.mobile;
import java.io.*;
import java.nio.charset.StandardCharsets;
import java.util.*;
public class IppJobsTest {
    static void attr(DataOutputStream d,int tag,String key,byte[] v)throws IOException{
        byte[] k=key.getBytes(StandardCharsets.UTF_8);d.writeByte(tag);d.writeShort(k.length);d.write(k);d.writeShort(v.length);d.write(v);
    }
    public static void main(String[] args)throws Exception{
        ByteArrayOutputStream b=new ByteArrayOutputStream();DataOutputStream d=new DataOutputStream(b);
        d.writeShort(0x0101);d.writeShort(0);d.writeInt(42);
        d.writeByte(1);
        attr(d,0x47,"attributes-charset","utf-8".getBytes(StandardCharsets.US_ASCII));
        attr(d,0x48,"attributes-natural-language","en".getBytes(StandardCharsets.US_ASCII));
        for(int i=1;i<=2;i++){
            d.writeByte(2);attr(d,0x21,"job-id",new byte[]{0,0,0,(byte)i});
            attr(d,0x23,"job-state",new byte[]{0,0,0,(byte)(i==1?3:9)});
            attr(d,0x42,"job-name",("Job "+i).getBytes(StandardCharsets.UTF_8));
        }
        d.writeByte(3);byte[] bytes=b.toByteArray();
        List<IppJobs.Entry> jobs=IppJobs.parse(bytes);
        assert jobs.size()==2;
        assert jobs.get(0).id==1&&jobs.get(0).cancellable();
        assert jobs.get(1).id==2&&!jobs.get(1).cancellable();
        try{IppJobs.parse(Arrays.copyOf(bytes,bytes.length-1));throw new AssertionError("missing delimiter accepted");}catch(IOException expected){}
        System.out.println("IPP queue grouping tests passed");
    }
}
