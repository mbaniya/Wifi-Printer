package org.wifiprinter.mobile;

import android.app.Activity;
import android.content.Intent;
import android.graphics.*;
import android.graphics.pdf.PdfRenderer;
import android.net.Uri;
import android.os.*;
import android.widget.*;
import com.googlecode.tesseract.android.TessBaseAPI;
import com.googlecode.tesseract.android.ResultIterator;
import com.tom_roush.pdfbox.android.PDFBoxResourceLoader;
import com.tom_roush.pdfbox.pdmodel.*;
import com.tom_roush.pdfbox.pdmodel.common.PDRectangle;
import com.tom_roush.pdfbox.pdmodel.font.PDType1Font;
import com.tom_roush.pdfbox.pdmodel.graphics.image.JPEGFactory;
import com.tom_roush.pdfbox.pdmodel.graphics.state.RenderingMode;
import com.tom_roush.pdfbox.text.PDFTextStripper;
import java.io.*;
import java.security.MessageDigest;
import java.util.concurrent.*;

public class OCRActivity extends Activity {
    private static final int PICK=71,SAVE=72,MAX=32*1024*1024;
    private static final String MODEL_HASH="7d4322bd2a7749724879683fc3912cb542f19906c83bcc1a52132556427170b2";
    private final ExecutorService worker=Executors.newSingleThreadExecutor();
    private byte[] input,pdfOutput;private TextView status;private EditText text;
    private Button pick,recognize,saveText,savePdf;private boolean busy,saveAsPdf;
    @Override public void onCreate(Bundle state){
        super.onCreate(state);LinearLayout form=new LinearLayout(this);form.setOrientation(LinearLayout.VERTICAL);
        int pad=(int)(16*getResources().getDisplayMetrics().density);form.setPadding(pad,pad,pad,pad);
        ScrollView scroll=new ScrollView(this);scroll.addView(form);setContentView(scroll);
        TextView title=new TextView(this);title.setText("Offline OCR");title.setTextSize(22);form.addView(title);
        status=new TextView(this);status.setText("English OCR runs entirely on this device. Choose an image or PDF (up to 10 pages).");form.addView(status);
        pick=button(form,"Choose image or PDF",()->{Intent i=new Intent(Intent.ACTION_OPEN_DOCUMENT);i.setType("*/*");i.putExtra(Intent.EXTRA_MIME_TYPES,new String[]{"image/*","application/pdf"});i.addCategory(Intent.CATEGORY_OPENABLE);startActivityForResult(i,PICK);});
        recognize=button(form,"Recognize text and create searchable copy",this::recognize);
        text=new EditText(this);text.setGravity(android.view.Gravity.TOP);text.setMinLines(6);text.setHint("Recognized text — review and edit");form.addView(text);
        text.addTextChangedListener(new android.text.TextWatcher(){public void beforeTextChanged(CharSequence s,int st,int c,int a){}public void onTextChanged(CharSequence s,int st,int before,int count){controls();}public void afterTextChanged(android.text.Editable e){}});
        saveText=button(form,"Export editable text",()->save(false));savePdf=button(form,"Export searchable PDF",()->save(true));
        TextView note=new TextView(this);note.setText("Searchable PDF is a raster copy with an invisible English text layer. Links, forms and vector detail are not preserved. Text edits here affect text export only.");form.addView(note);
        button(form,"Back",this::finish);controls();
    }
    private Button button(LinearLayout l,String label,Runnable r){Button b=new Button(this);b.setText(label);l.addView(b);b.setOnClickListener(v->r.run());return b;}
    private void controls(){if(savePdf==null)return;pick.setEnabled(!busy);recognize.setEnabled(!busy&&input!=null);saveText.setEnabled(!busy&&text.length()>0);savePdf.setEnabled(!busy&&pdfOutput!=null);}
    private void report(String s){if(isDestroyed())return;busy=false;status.setText(s);controls();}
    private void save(boolean pdf){
        if(busy)return;saveAsPdf=pdf;Intent i=new Intent(Intent.ACTION_CREATE_DOCUMENT);i.setType(pdf?"application/pdf":"text/plain");i.addCategory(Intent.CATEGORY_OPENABLE);i.putExtra(Intent.EXTRA_TITLE,pdf?"Searchable.pdf":"Recognized.txt");startActivityForResult(i,SAVE);
    }
    @Override protected void onActivityResult(int request,int code,Intent data){
        super.onActivityResult(request,code,data);if(code!=RESULT_OK||data==null||data.getData()==null||busy)return;
        Uri uri=data.getData();busy=true;controls();
        if(request==PICK){
            input=null;pdfOutput=null;text.setText("");worker.execute(()->{
                try(InputStream in=getContentResolver().openInputStream(uri)){
                    if(in==null)throw new IOException("Cannot open file.");byte[] bytes=Transport.read(in,MAX);
                    if(bytes.length==0)throw new IOException("Empty input.");
                    runOnUiThread(()->{input=bytes;report("Ready to recognize.");});
                }catch(Exception e){runOnUiThread(()->report("Open failed: "+e.getMessage()));}
            });
        }else if(request==SAVE){
            byte[] bytes=saveAsPdf?pdfOutput:text.getText().toString().getBytes(java.nio.charset.StandardCharsets.UTF_8);
            if(bytes==null){report("No output.");return;}
            worker.execute(()->{try(OutputStream out=getContentResolver().openOutputStream(uri,"w")){
                if(out==null)throw new IOException("Cannot open destination.");out.write(bytes);out.flush();runOnUiThread(()->report("Exported. Original unchanged."));
            }catch(Exception e){runOnUiThread(()->report("Export failed: "+e.getMessage()));}});
        }else report("No action.");
    }
    private File model()throws Exception{
        File base=new File(getFilesDir(),"ocr-4.1.0"),dir=new File(base,"tessdata");dir.mkdirs();
        File file=new File(dir,"eng.traineddata");
        if(file.isFile()&&hash(file).equals(MODEL_HASH))return base;
        File tmp=File.createTempFile("eng-",".tmp",dir);
        try{
            try(InputStream in=getAssets().open("tessdata/eng.traineddata");FileOutputStream out=new FileOutputStream(tmp)){
                out.write(Transport.read(in,8*1024*1024));
            }
            if(!hash(tmp).equals(MODEL_HASH))throw new IOException("OCR model verification failed.");
            if(file.exists()&&!file.delete())throw new IOException("Cannot replace OCR model.");
            if(!tmp.renameTo(file))throw new IOException("Cannot install OCR model.");
            return base;
        }finally{tmp.delete();}
    }
    private static String hash(File file)throws Exception{
        MessageDigest d=MessageDigest.getInstance("SHA-256");try(InputStream in=new FileInputStream(file)){byte[] b=new byte[8192];int n;while((n=in.read(b))!=-1)d.update(b,0,n);}
        StringBuilder s=new StringBuilder();for(byte b:d.digest())s.append(String.format(java.util.Locale.ROOT,"%02x",b&255));return s.toString();
    }
    private void recognize(){
        if(input==null||busy)return;byte[] bytes=input;busy=true;pdfOutput=null;text.setText("");controls();status.setText("Recognizing locally…");
        worker.execute(()->{
            File temp=null;TessBaseAPI tess=null;
            try{
                PDFBoxResourceLoader.init(getApplicationContext());File models=model();
                tess=new TessBaseAPI();if(!tess.init(models.getAbsolutePath(),"eng"))throw new IOException("Could not initialize OCR.");
                StringBuilder recognized=new StringBuilder();
                try(PDDocument result=new PDDocument(TextPdf.memory(this))){
                    boolean isPdf=bytes.length>=5&&new String(bytes,0,5,java.nio.charset.StandardCharsets.US_ASCII).equals("%PDF-");
                    int count=1;
                    if(isPdf){
                        temp=File.createTempFile("ocr-input-",".pdf",getCacheDir());
                        try(FileOutputStream out=new FileOutputStream(temp)){out.write(bytes);}
                        try(PDDocument source=PDDocument.load(temp,TextPdf.memory(this))){
                            if(source.isEncrypted()||!source.getCurrentAccessPermission().canExtractContent())throw new IOException("Choose an unrestricted PDF.");
                        }
                        try(PdfRenderer renderer=new PdfRenderer(ParcelFileDescriptor.open(temp,ParcelFileDescriptor.MODE_READ_ONLY))){
                            count=renderer.getPageCount();if(count<1||count>10)throw new IOException("Choose 1–10 pages.");
                            for(int i=0;i<count;i++){
                                if(Thread.currentThread().isInterrupted())throw new IOException("Canceled.");
                                try(PdfRenderer.Page p=renderer.openPage(i)){
                                    int w=p.getWidth(),h=p.getHeight();if(w<1||h<1||w>5000||h>5000)throw new IOException("Invalid page dimensions.");
                                    float scale=Math.min(3f,2200f/Math.max(w,h));int pw=Math.max(1,Math.round(w*scale)),ph=Math.max(1,Math.round(h*scale));
                                    Bitmap image=Bitmap.createBitmap(pw,ph,Bitmap.Config.ARGB_8888);
                                    try{image.eraseColor(Color.WHITE);Matrix m=new Matrix();m.setScale((float)pw/w,(float)ph/h);p.render(image,null,m,PdfRenderer.Page.RENDER_MODE_FOR_DISPLAY);
                                        recognized.append("Page ").append(i+1).append("\n").append(addPage(result,tess,image,w,h)).append("\n\n");
                                    }finally{image.recycle();}
                                }
                            }
                        }
                    }else{
                        Bitmap image=ScanActivity.decode(bytes);
                        try{float ratio=842f/Math.max(image.getWidth(),image.getHeight());recognized.append(addPage(result,tess,image,Math.max(1,image.getWidth()*ratio),Math.max(1,image.getHeight()*ratio)));}
                        finally{image.recycle();}
                    }
                    ByteArrayOutputStream out=new ByteArrayOutputStream();
                    result.save(new FilterOutputStream(out){
                        int count;
                        public void write(int b)throws IOException{if(count>=TextPdf.LIMIT)throw new IOException("PDF exceeds limit.");this.out.write(b);count++;}
                        public void write(byte[] b,int off,int len)throws IOException{if(len>TextPdf.LIMIT-count)throw new IOException("PDF exceeds limit.");this.out.write(b,off,len);count+=len;}
                    });
                    byte[] output=out.toByteArray();boolean searchable;
                    try(PDDocument check=PDDocument.load(new ByteArrayInputStream(output),TextPdf.memory(this))){
                        searchable=check.getNumberOfPages()==count&&!new PDFTextStripper().getText(check).trim().isEmpty();
                    }
                    String words=recognized.toString().trim();
                    runOnUiThread(()->{if(isDestroyed())return;text.setText(words);pdfOutput=searchable?output:null;report(searchable?"Searchable copy created. Review the text and page appearance.":"No extractable text layer; only recognized text can be exported.");});
                }
            }catch(Exception e){runOnUiThread(()->report("OCR failed: "+e.getMessage()));}
            catch(OutOfMemoryError e){runOnUiThread(()->report("Not enough memory; use fewer pages."));}
            finally{if(tess!=null)tess.recycle();if(temp!=null)temp.delete();}
        });
    }
    static String addPage(PDDocument doc,TessBaseAPI tess,Bitmap bitmap,float w,float h)throws IOException{
        tess.setImage(bitmap);String recognized=tess.getUTF8Text();if(recognized==null)recognized="";
        PDPage page=new PDPage(new PDRectangle(w,h));doc.addPage(page);
        try(PDPageContentStream stream=new PDPageContentStream(doc,page)){
            stream.drawImage(JPEGFactory.createFromImage(doc,bitmap,0.85f),0,0,w,h);
            ResultIterator iterator=tess.getResultIterator();if(iterator==null)return recognized;
            try{
                int level=TessBaseAPI.PageIteratorLevel.RIL_WORD;iterator.begin();int n=0;
                do{
                    if(++n>20000)throw new IOException("Too many OCR words.");
                    String word=iterator.getUTF8Text(level);Rect box=iterator.getBoundingRect(level);
                    if(word==null||word.trim().isEmpty()||box.width()<=0||box.height()<=0)continue;
                    word=word.replaceAll("[^\\x20-\\x7E]","").trim();if(word.isEmpty())continue;
                    float font=Math.max(1,box.height()*h/bitmap.getHeight());
                    float nominal=PDType1Font.HELVETICA.getStringWidth(word)/1000f*font;
                    if(nominal<=0)continue;
                    float width=box.width()*w/bitmap.getWidth();
                    stream.beginText();stream.setFont(PDType1Font.HELVETICA,font);stream.setRenderingMode(RenderingMode.NEITHER);
                    stream.setHorizontalScaling(Math.max(1,Math.min(1000,100*width/nominal)));
                    stream.newLineAtOffset(box.left*w/bitmap.getWidth(),h-box.bottom*h/bitmap.getHeight());stream.showText(word);stream.endText();
                }while(iterator.next(level));
            }finally{iterator.delete();}
        }
        return recognized;
    }
    @Override protected void onDestroy(){worker.shutdownNow();super.onDestroy();}
}
