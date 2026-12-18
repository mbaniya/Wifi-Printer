package org.wifiprinter.mobile;

import android.content.Context;
import android.graphics.*;
import androidx.test.ext.junit.runners.AndroidJUnit4;
import androidx.test.platform.app.InstrumentationRegistry;
import com.googlecode.tesseract.android.TessBaseAPI;
import com.tom_roush.pdfbox.android.PDFBoxResourceLoader;
import com.tom_roush.pdfbox.pdmodel.*;
import com.tom_roush.pdfbox.pdmodel.font.PDType1Font;
import com.tom_roush.pdfbox.text.PDFTextStripper;
import java.io.*;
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
    @Test public void preserveTextAndOrder()throws Exception{
        Context c=context();PDFBoxResourceLoader.init(c);File source=File.createTempFile("fixture-",".pdf",c.getCacheDir());
        try{
            try(PDDocument doc=new PDDocument()){
                for(String title:new String[]{"FIRST PAGE","SECOND PAGE"}){
                    PDPage p=new PDPage();doc.addPage(p);
                    try(PDPageContentStream stream=new PDPageContentStream(doc,p)){
                        stream.beginText();stream.setFont(PDType1Font.HELVETICA,24);stream.newLineAtOffset(40,700);stream.showText(title);stream.endText();
                    }
                }doc.save(source);
            }
            byte[] edited=TextPdf.assemble(c,Arrays.asList(source,source),Arrays.asList(1,0));
            try(PDDocument result=PDDocument.load(edited)){
                assertEquals(2,result.getNumberOfPages());String text=new PDFTextStripper().getText(result);
                assertTrue(text.contains("FIRST PAGE"));assertTrue(text.indexOf("SECOND PAGE")<text.indexOf("FIRST PAGE"));
            }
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
