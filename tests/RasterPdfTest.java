package org.wifiprinter.mobile;
import java.io.*;
import java.nio.charset.StandardCharsets;
public class RasterPdfTest {
    public static void main(String[] args)throws Exception{
        // Structural test only; synthetic JPEG marker bytes are not an actual image.
        byte[] fixture={(byte)255,(byte)216,1,2,(byte)255,(byte)217};
        RasterPdf writer=new RasterPdf(2);
        writer.page(fixture,100,200,50,100);
        try{writer.finish();throw new AssertionError("unfinished PDF accepted");}catch(IOException expected){}
        writer.page(fixture,200,100,100,50);
        String pdf=new String(writer.finish(),StandardCharsets.ISO_8859_1);
        assert pdf.startsWith("%PDF-1.4");
        assert pdf.contains("/Count 2 /Kids [3 0 R 6 0 R ]");
        assert pdf.contains("/MediaBox [0 0 100 50]");
        assert pdf.contains("/Filter /DCTDecode");
        int xref=Integer.parseInt(pdf.split("startxref\\n")[1].split("\\n")[0]);
        assert pdf.substring(xref).startsWith("xref\n");
        String[] records=pdf.substring(xref).split("\\n");
        for(int i=1;i<=8;i++){int offset=Integer.parseInt(records[i+2].substring(0,10));assert pdf.substring(offset).startsWith(i+" 0 obj");}
        try{new RasterPdf(41);throw new AssertionError("page limit not enforced");}catch(IOException expected){}
        System.out.println("Raster PDF structural tests passed");
    }
}
