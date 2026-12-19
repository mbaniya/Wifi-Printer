package org.wifiprinter.mobile;

import android.content.Context;
import android.graphics.*;
import androidx.test.ext.junit.runners.AndroidJUnit4;
import androidx.test.platform.app.InstrumentationRegistry;
import com.googlecode.tesseract.android.TessBaseAPI;
import com.tom_roush.pdfbox.android.PDFBoxResourceLoader;
import com.tom_roush.pdfbox.pdmodel.*;
import com.tom_roush.pdfbox.pdmodel.font.PDType1Font;
import com.tom_roush.pdfbox.pdmodel.common.PDRectangle;
import com.tom_roush.pdfbox.text.PDFTextStripper;
import java.io.*;
import java.security.MessageDigest;
import java.util.*;
import org.junit.Test;
import org.junit.runner.RunWith;
import static org.junit.Assert.*;

@RunWith(AndroidJUnit4.class)
public class DocumentRegressionTest {
    private Context context(){return InstrumentationRegistry.getInstrumentation().getTargetContext();}
    @Test public void imageConversionAndBatchPdf()throws Exception{
        PDFBoxResourceLoader.init(context());
        Bitmap image=Bitmap.createBitmap(1000,500,Bitmap.Config.ARGB_8888);
        byte[] raw;
        try{image.eraseColor(Color.WHITE);ByteArrayOutputStream source=new ByteArrayOutputStream();assertTrue(image.compress(Bitmap.CompressFormat.PNG,100,source));raw=source.toByteArray();}
        finally{image.recycle();}
        byte[] jpg=DocumentToolsActivity.convert(raw,400,60,false);
        BitmapFactory.Options bounds=new BitmapFactory.Options();bounds.inJustDecodeBounds=true;BitmapFactory.decodeByteArray(jpg,0,jpg.length,bounds);
        assertEquals(400,bounds.outWidth);assertEquals(200,bounds.outHeight);
        RasterPdf batch=new RasterPdf(2);batch.page(jpg,400,200,400,200);batch.page(jpg,400,200,400,200);
        try(PDDocument pdf=PDDocument.load(batch.finish())){assertEquals(2,pdf.getNumberOfPages());}
    }
    // Independent expectations: do not derive the text or geometry from the produced PDF.
    private static final class ExpectedPage {
        final String title;
        final float width,height,cropX,cropY,cropWidth,cropHeight;
        final int rotation;
        ExpectedPage(String title,float width,float height,float cropX,float cropY,
                     float cropWidth,float cropHeight,int rotation){
            this.title=title;this.width=width;this.height=height;
            this.cropX=cropX;this.cropY=cropY;this.cropWidth=cropWidth;
            this.cropHeight=cropHeight;this.rotation=rotation;
        }
        ExpectedPage withText(String value){
            return new ExpectedPage(value,width,height,cropX,cropY,cropWidth,cropHeight,rotation);
        }
    }
    private static final ExpectedPage FIRST=new ExpectedPage("FIRST PAGE",360,540,8,12,330,500,0);
    private static final ExpectedPage SECOND=new ExpectedPage("SECOND PAGE",620,370,5,10,590,340,0);
    private static final ExpectedPage THIRD=new ExpectedPage("THIRD PAGE",400,640,12,20,360,580,90);

    private static void fixture(OutputStream out,ExpectedPage... pages)throws IOException{
        try(PDDocument doc=new PDDocument()){
            for(ExpectedPage expected:pages){
                PDPage page=new PDPage(new PDRectangle(expected.width,expected.height));
                page.setCropBox(new PDRectangle(expected.cropX,expected.cropY,expected.cropWidth,expected.cropHeight));
                page.setRotation(expected.rotation);
                doc.addPage(page);
                if(!expected.title.isEmpty()){
                    try(PDPageContentStream stream=new PDPageContentStream(doc,page)){
                        stream.beginText();stream.setFont(PDType1Font.HELVETICA,24);
                        stream.newLineAtOffset(40,100);stream.showText(expected.title);stream.endText();
                    }
                }
            }
            doc.save(out);
        }
    }
    private static void fixture(File file,ExpectedPage... pages)throws IOException{
        try(OutputStream out=new FileOutputStream(file)){fixture(out,pages);}
    }
    private static byte[] fixture(ExpectedPage... pages)throws IOException{
        ByteArrayOutputStream bytes=new ByteArrayOutputStream();
        fixture(bytes,pages);return bytes.toByteArray();
    }
    private static void verifyBox(String message,PDRectangle actual,float x,float y,float width,float height){
        assertEquals(message+" x",x,actual.getLowerLeftX(),0.01f);
        assertEquals(message+" y",y,actual.getLowerLeftY(),0.01f);
        assertEquals(message+" width",width,actual.getWidth(),0.01f);
        assertEquals(message+" height",height,actual.getHeight(),0.01f);
    }
    private static void verifyPages(byte[] pdf,ExpectedPage... pages)throws IOException{
        try(PDDocument doc=PDDocument.load(pdf)){
            assertEquals("page count",pages.length,doc.getNumberOfPages());
            for(int index=0;index<pages.length;index++){
                ExpectedPage expected=pages[index];
                String prefix="page "+(index+1);
                PDPage page=doc.getPage(index);
                verifyBox(prefix+" media box",page.getMediaBox(),0,0,expected.width,expected.height);
                verifyBox(prefix+" crop box",page.getCropBox(),expected.cropX,expected.cropY,
                          expected.cropWidth,expected.cropHeight);
                assertEquals(prefix+" rotation",expected.rotation,page.getRotation());
                boolean rotated=expected.rotation==90||expected.rotation==270;
                boolean expectedLandscape=rotated?expected.height>expected.width:expected.width>expected.height;
                boolean actualRotated=page.getRotation()==90||page.getRotation()==270;
                boolean actualLandscape=actualRotated?page.getMediaBox().getHeight()>page.getMediaBox().getWidth()
                        :page.getMediaBox().getWidth()>page.getMediaBox().getHeight();
                assertEquals(prefix+" display orientation",expectedLandscape,actualLandscape);
                // Check geometry on the original output first. PDFBox 2.0.27 guesses
                // extra word separators on rotated text. Read in the authored coordinates
                // of this in-memory test copy, then restore the verified rotation.
                int rotation=page.getRotation();
                try{
                    page.setRotation(0);
                    PDFTextStripper reader=new PDFTextStripper();
                    reader.setStartPage(index+1);reader.setEndPage(index+1);
                    String actual=reader.getText(doc).replaceAll("\\s+"," ").trim();
                    assertEquals(prefix+" text",expected.title,actual);
                }finally{page.setRotation(rotation);}
            }
        }
    }
    private static byte[] hash(File file)throws Exception{
        MessageDigest digest=MessageDigest.getInstance("SHA-256");
        byte[] buffer=new byte[8192];
        try(InputStream in=new FileInputStream(file)){
            int n;while((n=in.read(buffer))!=-1)digest.update(buffer,0,n);
        }
        return digest.digest();
    }
    @Test public void preserveTextAndOrder()throws Exception{
        Context c=context();PDFBoxResourceLoader.init(c);
        File source=File.createTempFile("fixture-",".pdf",c.getCacheDir());
        File secondSource=File.createTempFile("fixture-",".pdf",c.getCacheDir());
        try{
            fixture(source,FIRST,SECOND,THIRD);
            fixture(secondSource,THIRD);
            byte[] sourceHash=hash(source),secondHash=hash(secondSource);
            // Reorder and preserve page geometry (portrait, landscape and rotated portrait).
            verifyPages(TextPdf.assemble(c,Arrays.asList(source,source,source),Arrays.asList(1,2,0)),
                        SECOND,THIRD,FIRST);
            assertArrayEquals("reorder source unchanged",sourceHash,hash(source));
            // Split/remove: choose only one or a subset of the source pages.
            verifyPages(TextPdf.assemble(c,Collections.singletonList(source),Collections.singletonList(1)),SECOND);
            verifyPages(TextPdf.assemble(c,Arrays.asList(source,source),Arrays.asList(0,2)),FIRST,THIRD);
            assertArrayEquals("split/remove source unchanged",sourceHash,hash(source));
            // Merge two inputs while choosing the output order.
            verifyPages(TextPdf.assemble(c,Arrays.asList(secondSource,source,source),Arrays.asList(0,1,0)),
                        THIRD,SECOND,FIRST);
            assertArrayEquals("merge first source unchanged",sourceHash,hash(source));
            assertArrayEquals("merge second source unchanged",secondHash,hash(secondSource));
            // Whole-document copy is the shared content path used by text-preserving compression.
            verifyPages(TextPdf.assemble(c,Arrays.asList(source,source,source),Arrays.asList(0,1,2)),
                        FIRST,SECOND,THIRD);
            assertArrayEquals("whole-document source unchanged",sourceHash,hash(source));
        }finally{source.delete();secondSource.delete();}
    }
    private static void expectValidationFailure(String scenario,byte[] badPdf,ExpectedPage... expected)throws IOException{
        boolean rejected=false;
        try{verifyPages(badPdf,expected);}
        catch(AssertionError expectedFailure){rejected=true;}
        assertTrue("validator must reject "+scenario,rejected);
    }
    @Test public void pageVerifierRejectsIncorrectOutput()throws Exception{
        PDFBoxResourceLoader.init(context());
        verifyPages(fixture(SECOND,FIRST),SECOND,FIRST);
        verifyPages(fixture(THIRD),THIRD);
        expectValidationFailure("rotated page missing text",fixture(THIRD.withText("")),THIRD);
        expectValidationFailure("rotated wrong spacing",fixture(THIRD.withText("TH IRD PAGE")),THIRD);
        expectValidationFailure("blank first page",fixture(SECOND.withText(""),FIRST),SECOND,FIRST);
        expectValidationFailure("missing second page",fixture(SECOND),SECOND,FIRST);
        expectValidationFailure("incorrect order",fixture(FIRST,SECOND),SECOND,FIRST);
        expectValidationFailure("duplicated page",fixture(SECOND,SECOND),SECOND,FIRST);
        expectValidationFailure("duplicated text",fixture(SECOND.withText("SECOND PAGE SECOND PAGE"),FIRST),SECOND,FIRST);
        expectValidationFailure("extra page",fixture(SECOND,FIRST,THIRD),SECOND,FIRST);
        ExpectedPage wrongDimensions=new ExpectedPage(SECOND.title,640,380,5,10,590,340,0);
        expectValidationFailure("wrong dimensions",fixture(wrongDimensions,FIRST),SECOND,FIRST);
        ExpectedPage wrongRotation=new ExpectedPage(SECOND.title,620,370,5,10,590,340,90);
        expectValidationFailure("wrong rotation",fixture(wrongRotation,FIRST),SECOND,FIRST);
        ExpectedPage wrongCrop=new ExpectedPage(SECOND.title,620,370,8,10,590,340,0);
        expectValidationFailure("wrong crop",fixture(wrongCrop,FIRST),SECOND,FIRST);
    }
    @Test public void failedPageSelectionPreservesOriginal()throws Exception{
        Context c=context();PDFBoxResourceLoader.init(c);
        File source=File.createTempFile("fixture-",".pdf",c.getCacheDir());
        try{
            fixture(source,FIRST,SECOND,THIRD);byte[] before=hash(source);
            boolean rejected=false;
            try{
                // The first page is valid; rejection must still preserve every byte of the source.
                TextPdf.assemble(c,Arrays.asList(source,source),Arrays.asList(0,3));
            }catch(IOException expected){rejected=true;}
            assertTrue("out-of-range page must be rejected",rejected);
            assertArrayEquals("failed operation source unchanged",before,hash(source));
        }finally{source.delete();}
    }
    @Test public void localOcrSearchableText()throws Exception{
        Context c=context();PDFBoxResourceLoader.init(c);
        File root=new File(c.getCacheDir(),"ocr-test-"+UUID.randomUUID()),models=new File(root,"tessdata");assertTrue(models.mkdirs());
        File model=new File(models,"eng.traineddata");
        TessBaseAPI tess=null;Bitmap bitmap=null;
        try{
            try(InputStream in=c.getAssets().open("tessdata/eng.traineddata");FileOutputStream out=new FileOutputStream(model)){out.write(Transport.read(in,8*1024*1024));}
            tess=new TessBaseAPI();assertTrue(tess.init(root.getAbsolutePath(),"eng"));
            bitmap=Bitmap.createBitmap(1400,500,Bitmap.Config.ARGB_8888);Canvas canvas=new Canvas(bitmap);canvas.drawColor(Color.WHITE);
            Paint paint=new Paint(Paint.ANTI_ALIAS_FLAG);paint.setColor(Color.BLACK);paint.setTypeface(Typeface.create("sans-serif",Typeface.NORMAL));paint.setTextSize(72);canvas.drawText("WIFI PRINTER TEST",80,200,paint);
            ByteArrayOutputStream bytes=new ByteArrayOutputStream();
            try(PDDocument doc=new PDDocument()){
                String recognized=OCRActivity.addPage(doc,tess,bitmap,700,250);assertTrue(recognized.toUpperCase(Locale.ROOT).contains("PRINTER"));doc.save(bytes);
            }
            try(PDDocument check=PDDocument.load(bytes.toByteArray())){assertEquals(1,check.getNumberOfPages());assertTrue(new PDFTextStripper().getText(check).toUpperCase(Locale.ROOT).contains("PRINTER"));}
        }finally{if(tess!=null)tess.recycle();if(bitmap!=null)bitmap.recycle();model.delete();models.delete();root.delete();}
    }
}
