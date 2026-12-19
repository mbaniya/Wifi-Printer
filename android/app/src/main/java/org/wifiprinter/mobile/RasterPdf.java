package org.wifiprinter.mobile;

import java.io.*;
import java.nio.charset.StandardCharsets;
import java.util.*;

/** Bounded image-only PDF writer. No external PDF parser or network dependency. */
final class RasterPdf {
    static final int LIMIT=48*1024*1024, MAX_PAGES=40;
    private final ByteArrayOutputStream out=new ByteArrayOutputStream();
    private final List<Integer> offsets=new ArrayList<>();
    private final int pages;
    private int written;
    RasterPdf(int pages)throws IOException{
        if(pages<1||pages>MAX_PAGES)throw new IOException("Choose 1–40 pages.");
        this.pages=pages;offsets.add(0);
        ascii("%PDF-1.4\n");
        object(1,"<< /Type /Catalog /Pages 2 0 R >>");
        StringBuilder kids=new StringBuilder();
        for(int i=0;i<pages;i++)kids.append(3+i*3).append(" 0 R ");
        object(2,"<< /Type /Pages /Count "+pages+" /Kids ["+kids+"] >>");
    }
    void page(byte[] jpeg,int pixelsW,int pixelsH,int pointsW,int pointsH)throws IOException{
        if(written>=pages||jpeg==null||jpeg.length<4||jpeg.length>LIMIT||
            (jpeg[0]&255)!=255||(jpeg[1]&255)!=216||(jpeg[jpeg.length-2]&255)!=255||(jpeg[jpeg.length-1]&255)!=217||
            pixelsW<1||pixelsH<1||pixelsW>3200||pixelsH>3200||pointsW<1||pointsH<1||pointsW>5000||pointsH>5000)
            throw new IOException("Invalid page image or dimensions.");
        int n=3+written*3;
        object(n,"<< /Type /Page /Parent 2 0 R /MediaBox [0 0 "+pointsW+" "+pointsH+"] /Resources << /XObject << /Im0 "+(n+2)+" 0 R >> >> /Contents "+(n+1)+" 0 R >>");
        byte[] paint=("q\n"+pointsW+" 0 0 "+pointsH+" 0 0 cm\n/Im0 Do\nQ\n").getBytes(StandardCharsets.US_ASCII);
        stream(n+1,"",paint);
        stream(n+2,"/Type /XObject /Subtype /Image /Width "+pixelsW+" /Height "+pixelsH+" /ColorSpace /DeviceRGB /BitsPerComponent 8 /Filter /DCTDecode",jpeg);
        written++;
    }
    byte[] finish()throws IOException{
        if(written!=pages)throw new IOException("Incomplete PDF.");
        int xref=out.size();ascii("xref\n0 "+offsets.size()+"\n0000000000 65535 f \n");
        for(int i=1;i<offsets.size();i++)ascii(String.format(Locale.ROOT,"%010d 00000 n \n",offsets.get(i)));
        ascii("trailer\n<< /Size "+offsets.size()+" /Root 1 0 R >>\nstartxref\n"+xref+"\n%%EOF\n");
        return out.toByteArray();
    }
    private void start(int n)throws IOException{
        if(n!=offsets.size())throw new IOException("Unexpected PDF object order.");
        offsets.add(out.size());ascii(n+" 0 obj\n");
    }
    private void object(int n,String body)throws IOException{start(n);ascii(body+"\nendobj\n");}
    private void stream(int n,String attrs,byte[] bytes)throws IOException{
        start(n);ascii("<< "+attrs+" /Length "+bytes.length+" >>\nstream\n");append(bytes);ascii("\nendstream\nendobj\n");
    }
    private void ascii(String s)throws IOException{append(s.getBytes(StandardCharsets.US_ASCII));}
    private void append(byte[] b)throws IOException{
        if(b.length>LIMIT-out.size())throw new IOException("Output exceeds 48 MB. Lower resolution or split the document.");
        out.write(b);
    }
}
