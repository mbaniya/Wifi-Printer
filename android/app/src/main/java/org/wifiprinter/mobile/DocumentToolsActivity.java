package org.wifiprinter.mobile;

import android.app.Activity;
import android.content.Intent;
import android.graphics.*;
import android.graphics.pdf.PdfDocument;
import android.media.ExifInterface;
import android.net.Uri;
import android.os.Bundle;
import android.view.View;
import android.widget.*;
import java.io.*;
import java.util.concurrent.*;

public class DocumentToolsActivity extends Activity {
    private static final int PICK=41, SAVE=42, LIMIT=32*1024*1024;
    private final ExecutorService worker=Executors.newSingleThreadExecutor();
    private byte[] input, result;
    private String mime="image/jpeg";
    private TextView status, qualityLabel, sizeLabel;
    private SeekBar quality, dimension;
    private Button choose, compress, convert, save;
    private boolean busy;
    @Override public void onCreate(Bundle state) {
        super.onCreate(state);
        LinearLayout form=new LinearLayout(this);form.setOrientation(LinearLayout.VERTICAL);
        int pad=(int)(20*getResources().getDisplayMetrics().density);
        form.setPadding(pad,pad,pad,pad);
        ScrollView scroll=new ScrollView(this);scroll.setClipToPadding(false);scroll.addView(form);setContentView(scroll);
        TextView title=new TextView(this);title.setText("Image tools");title.setTextSize(22);form.addView(title);
        status=new TextView(this);status.setText("Choose an image. Processing is local; the original is unchanged.");form.addView(status);
        choose=button(form,"Choose image",()->{
            Intent i=new Intent(Intent.ACTION_OPEN_DOCUMENT);i.setType("image/*");i.addCategory(Intent.CATEGORY_OPENABLE);startActivityForResult(i,PICK);
        });
        qualityLabel=new TextView(this);form.addView(qualityLabel);
        quality=new SeekBar(this);quality.setMax(80);quality.setProgress(50);form.addView(quality);
        sizeLabel=new TextView(this);form.addView(sizeLabel);
        dimension=new SeekBar(this);dimension.setMax(28);dimension.setProgress(12);form.addView(dimension);
        SeekBar.OnSeekBarChangeListener listener=new SeekBar.OnSeekBarChangeListener(){
            public void onProgressChanged(SeekBar s,int p,boolean fromUser){labels();}
            public void onStartTrackingTouch(SeekBar s){}
            public void onStopTrackingTouch(SeekBar s){}
        };
        quality.setOnSeekBarChangeListener(listener);dimension.setOnSeekBarChangeListener(listener);labels();
        compress=button(form,"Compress to JPEG",()->process(false));
        convert=button(form,"Convert to PDF",()->process(true));
        save=button(form,"Save result",()->{
            if(result==null)return;
            Intent i=new Intent(Intent.ACTION_CREATE_DOCUMENT);i.setType(mime);i.addCategory(Intent.CATEGORY_OPENABLE);
            i.putExtra(Intent.EXTRA_TITLE,mime.equals("application/pdf")?"Converted.pdf":"Compressed.jpg");startActivityForResult(i,SAVE);
        });
        button(form,"Back",this::finish);controls();
    }
    private Button button(LinearLayout l,String title,Runnable action){Button b=new Button(this);b.setText(title);l.addView(b);b.setOnClickListener(v->action.run());return b;}
    private void labels(){qualityLabel.setText("JPEG quality: "+(20+quality.getProgress())+"%");sizeLabel.setText("Maximum side: "+(400+dimension.getProgress()*100)+" px");}
    private void controls(){choose.setEnabled(!busy);compress.setEnabled(!busy&&input!=null);convert.setEnabled(!busy&&input!=null);save.setEnabled(!busy&&result!=null);}
    private void report(String text){runOnUiThread(()->{if(isDestroyed())return;busy=false;status.setText(text);controls();});}
    @Override protected void onActivityResult(int request,int code,Intent data){
        super.onActivityResult(request,code,data);
        if(code!=RESULT_OK||data==null||data.getData()==null||busy)return;
        Uri uri=data.getData();busy=true;controls();
        if(request==PICK){
            input=null;result=null;status.setText("Opening image…");
            worker.execute(()->{
                try(InputStream in=getContentResolver().openInputStream(uri)){
                    if(in==null)throw new IOException("Cannot open image.");
                    byte[] bytes=Transport.read(in,LIMIT);
                    BitmapFactory.Options bounds=new BitmapFactory.Options();bounds.inJustDecodeBounds=true;
                    BitmapFactory.decodeByteArray(bytes,0,bytes.length,bounds);
                    if(bounds.outWidth<=0||bounds.outHeight<=0)throw new IOException("Unsupported image.");
                    input=bytes;report("Original: "+android.text.format.Formatter.formatFileSize(this,bytes.length));
                }catch(Exception e){report("Cannot open image: "+e.getMessage());}
            });
        }else if(request==SAVE&&result!=null){
            final byte[] bytes=result;
            worker.execute(()->{try(OutputStream out=getContentResolver().openOutputStream(uri,"w")){
                if(out==null)throw new IOException("Cannot create output.");out.write(bytes);out.flush();
                report("Saved. Original unchanged.");
            }catch(Exception e){report("Save failed: "+e.getMessage());}});
        }else{busy=false;controls();}
    }
    private void process(boolean pdf){
        if(input==null||busy)return;
        byte[] bytes=input;int max=400+dimension.getProgress()*100,q=20+quality.getProgress();
        result=null;busy=true;controls();status.setText("Processing locally…");
        worker.execute(()->{
            try{
                byte[] output=convert(bytes,max,q,pdf);
                result=output;mime=pdf?"application/pdf":"image/jpeg";
                report("Original: "+android.text.format.Formatter.formatFileSize(this,bytes.length)
                    +"\nOutput: "+android.text.format.Formatter.formatFileSize(this,output.length)
                    +(!pdf&&output.length>=bytes.length?"\nNot smaller; try lower quality or resolution.":"")
                    +"\nReady to save.");
            }catch(Exception e){report("Processing failed: "+e.getMessage());}
            catch(OutOfMemoryError e){report("Image is too large. Try a smaller image.");}
        });
    }
    private static byte[] convert(byte[] bytes,int max,int quality,boolean pdf)throws Exception{
        BitmapFactory.Options b=new BitmapFactory.Options();b.inJustDecodeBounds=true;
        BitmapFactory.decodeByteArray(bytes,0,bytes.length,b);
        if(b.outWidth<1||b.outHeight<1)throw new IOException("Invalid image.");
        b.inSampleSize=1;
        while(Math.max(b.outWidth,b.outHeight)/b.inSampleSize>max*2)b.inSampleSize*=2;
        b.inJustDecodeBounds=false;
        Bitmap image=BitmapFactory.decodeByteArray(bytes,0,bytes.length,b);
        if(image==null)throw new IOException("Image decoding failed.");
        try{
            Matrix m=new Matrix();int orientation=1;
            try{orientation=new ExifInterface(new ByteArrayInputStream(bytes)).getAttributeInt(ExifInterface.TAG_ORIENTATION,1);}catch(IOException ignored){}
            switch(orientation){
                case 2:m.setScale(-1,1);break;case 3:m.setRotate(180);break;case 4:m.setScale(1,-1);break;
                case 5:m.setRotate(90);m.postScale(-1,1);break;case 6:m.setRotate(90);break;
                case 7:m.setRotate(-90);m.postScale(-1,1);break;case 8:m.setRotate(-90);break;
            }
            float ratio=Math.min(1f,(float)max/Math.max(image.getWidth(),image.getHeight()));m.postScale(ratio,ratio);
            Bitmap transformed=Bitmap.createBitmap(image,0,0,image.getWidth(),image.getHeight(),m,true);
            if(transformed!=image){image.recycle();image=transformed;}
            ByteArrayOutputStream out=new ByteArrayOutputStream();
            if(pdf){
                PdfDocument doc=new PdfDocument();
                try{
                    PdfDocument.Page page=doc.startPage(new PdfDocument.PageInfo.Builder(595,842,1).create());
                    Canvas canvas=page.getCanvas();canvas.drawColor(Color.WHITE);
                    float scale=Math.min(595f/image.getWidth(),842f/image.getHeight());
                    float w=image.getWidth()*scale,h=image.getHeight()*scale;
                    canvas.drawBitmap(image,null,new RectF((595-w)/2,(842-h)/2,(595+w)/2,(842+h)/2),new Paint(Paint.FILTER_BITMAP_FLAG));
                    doc.finishPage(page);doc.writeTo(out);
                }finally{doc.close();}
            }else{
                Bitmap opaque=Bitmap.createBitmap(image.getWidth(),image.getHeight(),Bitmap.Config.ARGB_8888);
                try{Canvas canvas=new Canvas(opaque);canvas.drawColor(Color.WHITE);canvas.drawBitmap(image,0,0,null);
                    if(!opaque.compress(Bitmap.CompressFormat.JPEG,quality,out))throw new IOException("JPEG encoding failed.");
                }finally{opaque.recycle();}
            }
            if(out.size()==0||out.size()>LIMIT)throw new IOException("Output exceeds size limit.");
            return out.toByteArray();
        }finally{image.recycle();}
    }
    @Override protected void onDestroy(){worker.shutdownNow();super.onDestroy();}
}
