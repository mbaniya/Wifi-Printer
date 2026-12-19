package org.wifiprinter.mobile;
import java.util.Arrays;
import java.io.IOException;
public class OptionsTest {
    public static void main(String[] args)throws Exception {
        int[] chosen=JobOptions.select("1, 3-5, 4",5);
        assert Arrays.equals(chosen,new int[]{0,2,3,4});
        assert Arrays.equals(JobOptions.subset(chosen,new int[][]{{1,1},{3,Integer.MAX_VALUE}}),new int[]{2,4});
        assert Arrays.equals(JobOptions.select("",1),new int[]{0});
        for(String bad:new String[]{"1,", "0","2-1","3-","1-5-","6"}) {
            try {JobOptions.select(bad,5); throw new AssertionError(bad);} catch(IOException expected){}
        }
        assert JobOptions.suggest("application/vnd.hp-PCLXL","")==5;
        assert JobOptions.suggest("image/PWG-raster, image/urf","")==6;
        assert JobOptions.suggest("","Brother DCP-1510")==2;
        assert JobOptions.suggest("application/pdf, application/octet-stream","Brother DCP-1510 series")==2;
        assert JobOptions.suggest("application/pdf","Other printer")==0;
        assert JobOptions.suggest("","BROTHER_DCP-1510_SERIES")==2;
        assert JobOptions.suggest("application/octet-stream","Brother DCP-15100")==5;
        assert JobOptions.suggest("application/vnd.hp-PCL","HP legacy laser")==3;
        assert JobOptions.suggest("application/postscript","Generic PostScript server")==4;
        assert JobOptions.suggest("application/octet-stream","Generic router")==5;
        assert new JobOptions(0,100,false,false,0,0).pixelHeight(false)==3408;
        System.out.println("Android job options passed");
    }
}
