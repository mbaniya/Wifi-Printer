package org.wifiprinter.mobile;

import android.app.Activity;
import android.content.Intent;
import android.net.Uri;
import android.os.Bundle;
import android.graphics.BitmapFactory;
import android.widget.*;
import java.io.*;
import java.util.*;
import java.util.concurrent.*;
import java.util.zip.*;

public class BatchActivity extends Activity {
    private static final int PICK=81,SAVE=82,OUTPUT_LIMIT=BatchLimits.OUTPUT;
    private final ExecutorService worker=Executors.newSingleThreadExecutor();
    private List<byte[]> inputs=Collections.emptyList();
    private byte[] output;private String mime;private boolean busy,pdfInputs,pickingPdf;
    private TextView status;private Button choose,choosePdf,zip,pdf,pdfCompress,save;private SeekBar quality,dimension;
    @Override public void onCreate(Bundle state){
        super.onCreate(state);
        LinearLayout form=new LinearLayout(this);form.setOrientation(LinearLayout.VERTICAL);int pad=(int)(16*getResources().getDisplayMetrics().density);form.setPadding(pad,pad,pad,pad);
        ScrollView scroll=new ScrollView(this);scroll.addView(form);setContentView(scroll);
        TextView title=new TextView(this);title.setText("Batch document tools");title.setTextSize(22);form.addView(title);
        status=new TextView(this);status.setText("Select up to 10 images or PDFs, totaling 32 MB. Originals stay unchanged.");form.addView(status);
        choose=button(form,"Choose images",()->pick(false));
        choosePdf=button(form,"Choose PDFs",()->pick(true));
        TextView q=new TextView(this),d=new TextView(this);form.addView(q);quality=new SeekBar(this);quality.setMax(80);quality.setProgress(50);form.addView(quality);form.addView(d);dimension=new SeekBar(this);dimension.setMax(20);dimension.setProgress(12);form.addView(dimension);
        Runnable labels=()->{q.setText("JPEG quality: "+(20+quality.getProgress())+"%");d.setText("Maximum side: "+(400+100*dimension.getProgress())+" px");};
        SeekBar.OnSeekBarChangeListener listener=new SeekBar.OnSeekBarChangeListener(){public void onProgressChanged(SeekBar s,int p,boolean u){labels.run();}public void onStartTrackingTouch(SeekBar s){}public void onStopTrackingTouch(SeekBar s){}};
        quality.setOnSeekBarChangeListener(listener);dimension.setOnSeekBarChangeListener(listener);labels.run();
        zip=button(form,"Compress images to ZIP",()->process(false));
        pdf=button(form,"Combine images into PDF",()->process(true));
        pdfCompress=button(form,"Try batch PDF compression (preserve text)",this::confirmPdfs);
        save=button(form,"Save result",()->{if(output==null)return;Intent i=new Intent(Intent.ACTION_CREATE_DOCUMENT);i.setType(mime);i.addCategory(Intent.CATEGORY_OPENABLE);i.putExtra(Intent.EXTRA_TITLE,mime.equals("application/pdf")?"Batch.pdf":"Compressed-files.zip");startActivityForResult(i,SAVE);});
        button(form,"Back",this::finish);controls();
    }
    private Button button(LinearLayout f,String label,Runnable r){Button b=new Button(this);b.setText(label);b.setAllCaps(false);f.addView(b);b.setOnClickListener(v->r.run());return b;}
    private void pick(boolean pdfs){
        pickingPdf=pdfs;Intent i=new Intent(Intent.ACTION_OPEN_DOCUMENT);i.setType(pdfs?"application/pdf":"image/*");i.addCategory(Intent.CATEGORY_OPENABLE);i.putExtra(Intent.EXTRA_ALLOW_MULTIPLE,true);startActivityForResult(i,PICK);
    }
    private void controls(){choose.setEnabled(!busy);choosePdf.setEnabled(!busy);zip.setEnabled(!busy&&!pdfInputs&&!inputs.isEmpty());pdf.setEnabled(!busy&&!pdfInputs&&!inputs.isEmpty());pdfCompress.setEnabled(!busy&&pdfInputs&&!inputs.isEmpty());save.setEnabled(!busy&&output!=null);quality.setEnabled(!busy&&!pdfInputs);dimension.setEnabled(!busy&&!pdfInputs);}
    private void report(String s){if(isDestroyed())return;busy=false;status.setText(s);controls();}
    private String size(long n){return android.text.format.Formatter.formatFileSize(this,n);}
    @Override protected void onActivityResult(int request,int code,Intent data){
        super.onActivityResult(request,code,data);if(code!=RESULT_OK||data==null||busy)return;
        if(request==PICK){
            List<Uri> uris=new ArrayList<>();if(data.getClipData()!=null){for(int i=0;i<data.getClipData().getItemCount();i++)uris.add(data.getClipData().getItemAt(i).getUri());}else if(data.getData()!=null)uris.add(data.getData());
            try{BatchLimits.checkCount(uris.size());}catch(IOException e){report(e.getMessage());return;}
            final boolean selectingPdf=pickingPdf;
            busy=true;inputs=Collections.emptyList();output=null;controls();status.setText("Opening files…");
            worker.execute(()->{try{
                List<byte[]> selected=new ArrayList<>();int total=0;
                for(Uri uri:uris){if(uri==null)throw new IOException("Missing input file.");
                    try(InputStream in=getContentResolver().openInputStream(uri)){
                        if(in==null)throw new IOException("Cannot open image.");byte[] bytes=Transport.read(in,BatchLimits.remaining(total));
                        if(selectingPdf){
                            if(bytes.length<5||!new String(bytes,0,5,java.nio.charset.StandardCharsets.US_ASCII).equals("%PDF-"))throw new IOException("Not a PDF.");
                        }else{
                            BitmapFactory.Options b=new BitmapFactory.Options();b.inJustDecodeBounds=true;BitmapFactory.decodeByteArray(bytes,0,bytes.length,b);
                            if(b.outWidth<1||b.outHeight<1)throw new IOException("Unsupported image #"+(selected.size()+1));
                        }
                        total+=bytes.length;selected.add(bytes);
                    }
                }
                final int n=total;runOnUiThread(()->{if(isDestroyed())return;inputs=selected;pdfInputs=selectingPdf;report(selected.size()+(selectingPdf?" PDFs · ":" images · ")+size(n));});
            }catch(Exception e){runOnUiThread(()->report("Input failed: "+e.getMessage()));}
            catch(OutOfMemoryError e){runOnUiThread(()->report("Not enough memory. Select fewer files."));}});
        }else if(request==SAVE&&data.getData()!=null&&output!=null){
            byte[] bytes=output;Uri uri=data.getData();busy=true;controls();worker.execute(()->{try(OutputStream out=getContentResolver().openOutputStream(uri,"w")){
                if(out==null)throw new IOException("Cannot create destination.");out.write(bytes);out.flush();runOnUiThread(()->report("Saved. Originals unchanged."));
            }catch(Exception e){runOnUiThread(()->report("Save failed: "+e.getMessage()));}});
        }
    }
    private void confirmPdfs(){
        if(busy||!pdfInputs||inputs.isEmpty())return;
        new android.app.AlertDialog.Builder(this).setTitle("Create compact PDF copies?")
            .setMessage("Preserves page drawing and extracted text where validation passes. Links, annotations, forms, signatures and document structure are not retained. Only smaller copies are exported; originals stay unchanged.")
            .setNegativeButton("Cancel",null).setPositiveButton("Compress",(d,w)->processPdfs()).show();
    }
    private void processPdfs(){
        List<byte[]> selected=new ArrayList<>(inputs);busy=true;output=null;controls();status.setText("Rewriting PDFs locally…");
        worker.execute(()->{
            int kept=0,skipped=0,failed=0,total=0,before=0;
            try{
                ByteArrayOutputStream bytes=new ByteArrayOutputStream();
                try(ZipOutputStream zipOut=new ZipOutputStream(BatchLimits.bounded(bytes,OUTPUT_LIMIT))){
                    for(int i=0;i<selected.size();i++){
                        if(Thread.currentThread().isInterrupted())throw new IOException("Canceled.");
                        byte[] source=selected.get(i);before+=source.length;File temp=null;byte[] compact;
                        try{
                            temp=File.createTempFile("batch-source-",".pdf",getCacheDir());
                            try(FileOutputStream out=new FileOutputStream(temp)){out.write(source);}
                            com.tom_roush.pdfbox.android.PDFBoxResourceLoader.init(getApplicationContext());
                            int count;
                            try(com.tom_roush.pdfbox.pdmodel.PDDocument doc=com.tom_roush.pdfbox.pdmodel.PDDocument.load(temp,TextPdf.memory(this))){
                                if(doc.isEncrypted()||!doc.getCurrentAccessPermission().canExtractContent())throw new IOException("Restricted document.");
                                count=doc.getNumberOfPages();
                            }
                            if(count<1||count>40)throw new IOException("Page limit.");
                            List<File> files=new ArrayList<>();List<Integer> indices=new ArrayList<>();
                            for(int n=0;n<count;n++){files.add(temp);indices.add(n);}
                            compact=TextPdf.assemble(this,files,indices);
                        }catch(Exception e){failed++;continue;}finally{if(temp!=null)temp.delete();}
                        if(compact.length>=source.length){skipped++;continue;}
                        if(compact.length>OUTPUT_LIMIT-total)throw new IOException("Output exceeds 48 MB.");
                        total+=compact.length;kept++;
                        zipOut.putNextEntry(new ZipEntry(String.format(Locale.ROOT,"Document-%02d.pdf",i+1)));zipOut.write(compact);zipOut.closeEntry();
                    }
                }
                byte[] result=bytes.toByteArray();if(result.length>OUTPUT_LIMIT)throw new IOException("Output exceeds 48 MB.");
                final int good=kept,unchanged=skipped,errors=failed,original=before;
                runOnUiThread(()->{if(isDestroyed())return;output=good>0?result:null;mime="application/zip";
                    report(good+" smaller PDF(s), "+unchanged+" not smaller, "+errors+" failed. Input "+size(original)+(good>0?" · ZIP "+size(result.length)+". Ready to save.":". No output.")+" Originals unchanged.");});
            }catch(Exception e){runOnUiThread(()->report("Batch failed: "+e.getMessage()));}catch(OutOfMemoryError e){runOnUiThread(()->report("Not enough memory. Select fewer PDFs."));}
        });
    }
    private void process(boolean makePdf){
        if(busy||inputs.isEmpty())return;List<byte[]> selected=new ArrayList<>(inputs);int q=20+quality.getProgress(),max=400+100*dimension.getProgress();
        busy=true;output=null;controls();status.setText("Processing locally…");
        worker.execute(()->{try{
            ByteArrayOutputStream bytes=new ByteArrayOutputStream();RasterPdf writer=makePdf?new RasterPdf(selected.size()):null;
            int original=0,converted=0,notSmaller=0,failed=0;
            try(ZipOutputStream zipOut=makePdf?null:new ZipOutputStream(BatchLimits.bounded(bytes,OUTPUT_LIMIT))){
                for(int i=0;i<selected.size();i++){
                    if(Thread.currentThread().isInterrupted())throw new IOException("Canceled.");
                    byte[] source=selected.get(i),jpg;
                    original+=source.length;
                    try{jpg=DocumentToolsActivity.convert(source,max,q,false);}
                    catch(IOException e){
                        // Never omit pages from an assembled document. Independent ZIP entries may fail separately.
                        if(makePdf)throw new IOException("Cannot convert page "+(i+1)+". No PDF created.",e);
                        failed++;continue;
                    }
                    if(jpg.length>OUTPUT_LIMIT-converted)throw new IOException("Output limit exceeded.");converted+=jpg.length;
                    if(jpg.length>=source.length)notSmaller++;
                    if(makePdf){
                        BitmapFactory.Options b=new BitmapFactory.Options();b.inJustDecodeBounds=true;BitmapFactory.decodeByteArray(jpg,0,jpg.length,b);
                        float ratio=Math.min(595f/b.outWidth,842f/b.outHeight);
                        writer.page(jpg,b.outWidth,b.outHeight,Math.max(1,Math.round(b.outWidth*ratio)),Math.max(1,Math.round(b.outHeight*ratio)));
                    }else{zipOut.putNextEntry(new ZipEntry(String.format(Locale.ROOT,"Image-%02d.jpg",i+1)));zipOut.write(jpg);zipOut.closeEntry();}
                }
            }
            byte[] result=makePdf?writer.finish():bytes.toByteArray();if(result.length>OUTPUT_LIMIT)throw new IOException("Output exceeds 48 MB.");
            if(failed==selected.size())throw new IOException("No images could be converted.");
            final int before=original,larger=notSmaller,errors=failed;runOnUiThread(()->{if(isDestroyed())return;output=result;mime=makePdf?"application/pdf":"application/zip";report((selected.size()-errors)+" images · "+errors+" failed · input "+size(before)+" · output "+size(result.length)+(!makePdf&&larger>0?" · "+larger+" JPEG(s) not smaller.":"")+". Ready to save.");});
        }catch(Exception e){runOnUiThread(()->report("Batch failed: "+e.getMessage()));}catch(OutOfMemoryError e){runOnUiThread(()->report("Not enough memory. Select fewer images."));}});
    }
    @Override protected void onDestroy(){worker.shutdownNow();super.onDestroy();}
}
