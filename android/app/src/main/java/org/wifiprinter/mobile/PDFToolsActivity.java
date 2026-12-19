package org.wifiprinter.mobile;

import android.app.Activity;
import android.app.AlertDialog;
import android.content.Intent;
import android.graphics.*;
import android.graphics.pdf.PdfRenderer;
import android.net.Uri;
import android.os.*;
import android.widget.*;
import java.io.*;
import java.util.*;
import java.util.concurrent.*;

public class PDFToolsActivity extends Activity {
    private static final int PICK=51,SAVE=52,INPUT_LIMIT=32*1024*1024;
    private final ExecutorService worker=Executors.newSingleThreadExecutor();
    private final List<Source> sources=new ArrayList<>();
    private final List<PageRef> pages=new ArrayList<>();
    private File work; private byte[] output; private int inputBytes;
    private TextView status, options;private LinearLayout list;private SeekBar resolution,quality;
    private Button add,clear,build,compress,save,preserve,compact;private boolean busy;
    private static final class Source{
        final File file;final String name;final int bytes,count;
        Source(File f,String n,int b,int c){file=f;name=n;bytes=b;count=c;}
    }
    private static final class PageRef{
        final Source source;final int index;
        PageRef(Source s,int i){source=s;index=i;}
    }
    @Override public void onCreate(Bundle state){
        super.onCreate(state);
        work=new File(getCacheDir(),"pdf-tools-"+UUID.randomUUID());work.mkdirs();
        LinearLayout form=new LinearLayout(this);form.setOrientation(LinearLayout.VERTICAL);int pad=(int)(16*getResources().getDisplayMetrics().density);form.setPadding(pad,pad,pad,pad);
        ScrollView scroll=new ScrollView(this);scroll.addView(form);setContentView(scroll);
        TextView title=new TextView(this);title.setText("PDF tools");title.setTextSize(22);form.addView(title);
        status=new TextView(this);status.setText("Add PDFs, select and reorder pages. Choose Preserve text for page content, or image-only mode for stronger compression. Originals stay unchanged.");form.addView(status);
        add=button(form,"Add PDF",()->{Intent i=new Intent(Intent.ACTION_OPEN_DOCUMENT);i.setType("application/pdf");i.addCategory(Intent.CATEGORY_OPENABLE);startActivityForResult(i,PICK);});
        clear=button(form,"Clear selection",()->{pages.clear();for(Source s:sources)s.file.delete();sources.clear();inputBytes=0;output=null;reload();});
        list=new LinearLayout(this);list.setOrientation(LinearLayout.VERTICAL);form.addView(list);
        options=new TextView(this);form.addView(options);
        resolution=new SeekBar(this);resolution.setMax(9);resolution.setProgress(6);form.addView(resolution);
        quality=new SeekBar(this);quality.setMax(60);quality.setProgress(35);form.addView(quality);
        SeekBar.OnSeekBarChangeListener l=new SeekBar.OnSeekBarChangeListener(){
            public void onProgressChanged(SeekBar s,int p,boolean user){labels();}
            public void onStartTrackingTouch(SeekBar s){}
            public void onStopTrackingTouch(SeekBar s){}
        };
        resolution.setOnSeekBarChangeListener(l);quality.setOnSeekBarChangeListener(l);labels();
        preserve=button(form,"Create PDF · preserve text",()->preserve(false));
        compact=button(form,"Try text-preserving compression",()->preserve(true));
        build=button(form,"Create selected pages (image-only)",()->confirm(false));
        compress=button(form,"Compress complete single PDF (image-only)",()->confirm(true));
        save=button(form,"Save new PDF",()->{if(output==null)return;Intent i=new Intent(Intent.ACTION_CREATE_DOCUMENT);i.setType("application/pdf");i.addCategory(Intent.CATEGORY_OPENABLE);i.putExtra(Intent.EXTRA_TITLE,"WiFi-Printer-document.pdf");startActivityForResult(i,SAVE);});
        button(form,"Back",this::finish);reload();
    }
    private Button button(LinearLayout l,String label,Runnable action){Button b=new Button(this);b.setText(label);l.addView(b);b.setOnClickListener(v->action.run());return b;}
    private void labels(){options.setText("Resolution: "+(72+12*resolution.getProgress())+" dpi · JPEG: "+(30+quality.getProgress())+"%");}
    private boolean completeSingle(){if(sources.size()!=1||pages.size()!=sources.get(0).count)return false;for(int i=0;i<pages.size();i++)if(pages.get(i).index!=i)return false;return true;}
    private void controls(){add.setEnabled(!busy);clear.setEnabled(!busy&&!sources.isEmpty());build.setEnabled(!busy&&!pages.isEmpty());preserve.setEnabled(!busy&&!pages.isEmpty());compact.setEnabled(!busy&&completeSingle());compress.setEnabled(!busy&&completeSingle());save.setEnabled(!busy&&output!=null);resolution.setEnabled(!busy);quality.setEnabled(!busy);enable(list,!busy);}
    private void enable(android.view.View v,boolean value){v.setEnabled(value);if(v instanceof android.view.ViewGroup){android.view.ViewGroup g=(android.view.ViewGroup)v;for(int i=0;i<g.getChildCount();i++)enable(g.getChildAt(i),value);}}
    private void reload(){
        list.removeAllViews();for(int i=0;i<pages.size();i++){
            final int index=i;PageRef p=pages.get(i);
            TextView row=new TextView(this);row.setText((i+1)+". "+p.source.name+" · page "+(p.index+1));list.addView(row);
            LinearLayout buttons=new LinearLayout(this);list.addView(buttons);
            button(buttons,"↑",()->move(index,-1));button(buttons,"↓",()->move(index,1));
            button(buttons,"Remove",()->{pages.remove(index);output=null;reload();});
        }controls();
    }
    private void move(int i,int offset){if(busy||i+offset<0||i+offset>=pages.size())return;Collections.swap(pages,i,i+offset);output=null;reload();}
    private String size(int n){return android.text.format.Formatter.formatFileSize(this,n);}
    private void report(String message){if(isDestroyed())return;busy=false;status.setText(message);reload();}
    @Override protected void onActivityResult(int request,int code,Intent data){
        super.onActivityResult(request,code,data);if(code!=RESULT_OK||data==null||data.getData()==null||busy)return;
        Uri uri=data.getData();busy=true;controls();
        if(request==PICK){
            final int remaining=INPUT_LIMIT-inputBytes, slots=RasterPdf.MAX_PAGES-pages.size();
            worker.execute(()->{
                File temp=null;
                try(InputStream in=getContentResolver().openInputStream(uri)){
                    if(in==null||remaining<1||slots<1)throw new IOException("Combined limit: 32 MB and 40 selected pages.");
                    byte[] bytes=Transport.read(in,remaining);if(bytes.length==0)throw new IOException("Empty PDF.");
                    temp=File.createTempFile("source-",".pdf",work);
                    try(FileOutputStream out=new FileOutputStream(temp)){out.write(bytes);}
                    int count;try(PdfRenderer renderer=new PdfRenderer(ParcelFileDescriptor.open(temp,ParcelFileDescriptor.MODE_READ_ONLY))){count=renderer.getPageCount();}
                    if(count<1||count>slots)throw new IOException("Combined page limit: 40 pages.");
                    String name="Document "+(sources.size()+1);
                    try(android.database.Cursor cur=getContentResolver().query(uri,null,null,null,null)){
                        if(cur!=null&&cur.moveToFirst()){int col=cur.getColumnIndex(android.provider.OpenableColumns.DISPLAY_NAME);if(col>=0&&cur.getString(col)!=null)name=cur.getString(col);}
                    }catch(Exception ignored){}
                    Source entry=new Source(temp,name,bytes.length,count);
                    runOnUiThread(()->{if(isDestroyed())return;sources.add(entry);inputBytes+=entry.bytes;for(int i=0;i<entry.count;i++)pages.add(new PageRef(entry,i));output=null;report(pages.size()+" selected pages · "+size(inputBytes)+" originals");});
                }catch(Exception e){if(temp!=null)temp.delete();runOnUiThread(()->report("Cannot open PDF: "+e.getMessage()));}
            });
        }else if(request==SAVE&&output!=null){
            byte[] bytes=output;worker.execute(()->{try(OutputStream stream=getContentResolver().openOutputStream(uri,"w")){
                if(stream==null)throw new IOException("Cannot open destination.");stream.write(bytes);stream.flush();runOnUiThread(()->report("Saved new PDF. Originals unchanged."));
            }catch(Exception e){runOnUiThread(()->report("Save failed: "+e.getMessage()));}});
        }else report("No output.");
    }
    private void preserve(boolean smaller){
        if(busy||pages.isEmpty()||(smaller&&!completeSingle()))return;
        new AlertDialog.Builder(this).setTitle("Preserve page content?")
            .setMessage("Keeps searchable text and page drawing content. Annotations, links, signatures, forms and document accessibility structure are not retained. Compression savings are not guaranteed.")
            .setNegativeButton("Cancel",null).setPositiveButton("Create",(d,w)->{
                List<File> files=new ArrayList<>();List<Integer> indices=new ArrayList<>();
                for(PageRef page:pages){files.add(page.source.file);indices.add(page.index);}
                int original=inputBytes;busy=true;output=null;controls();status.setText("Copying PDF page content…");
                worker.execute(()->{
                    try{
                        byte[] data=TextPdf.assemble(this,files,indices);
                        runOnUiThread(()->{if(isDestroyed())return;
                            if(smaller&&data.length>=original){report("No smaller text-preserving result. Original unchanged.");return;}
                            output=data;report(indices.size()+" pages · "+size(data.length)+" · text extraction verified. Review appearance before export.");
                        });
                    }catch(Exception e){runOnUiThread(()->report("PDF copy failed: "+e.getMessage()));}
                    catch(OutOfMemoryError e){runOnUiThread(()->report("Insufficient memory. Use fewer pages."));}
                });
            }).show();
    }
    private void confirm(boolean smaller){
        if(busy||pages.isEmpty())return;
        new AlertDialog.Builder(this).setTitle("Create image-only PDF?")
            .setMessage("All selected pages will be rendered as images. Text search, forms and links will be lost. The originals are unchanged.")
            .setNegativeButton("Cancel",null).setPositiveButton("Create",(d,w)->process(smaller)).show();
    }
    private void process(boolean smaller){
        if(busy||pages.isEmpty()||(smaller&&!completeSingle()))return;
        List<PageRef> selected=new ArrayList<>(pages);int dpi=72+12*resolution.getProgress(),q=30+quality.getProgress(),original=inputBytes;
        busy=true;output=null;controls();status.setText("Processing "+selected.size()+" pages…");
        worker.execute(()->{
            try{
                RasterPdf writer=new RasterPdf(selected.size());
                for(PageRef ref:selected){
                    if(Thread.currentThread().isInterrupted())throw new IOException("Canceled.");
                    try(PdfRenderer renderer=new PdfRenderer(ParcelFileDescriptor.open(ref.source.file,ParcelFileDescriptor.MODE_READ_ONLY));PdfRenderer.Page page=renderer.openPage(ref.index)){
                        int pw=page.getWidth(),ph=page.getHeight();
                        if(pw<1||ph<1||pw>5000||ph>5000)throw new IOException("Unsupported page size.");
                        float scale=Math.min(dpi/72f,2400f/Math.max(pw,ph));int width=Math.max(1,Math.round(pw*scale)),height=Math.max(1,Math.round(ph*scale));
                        Bitmap bitmap=Bitmap.createBitmap(width,height,Bitmap.Config.ARGB_8888);
                        try{
                            bitmap.eraseColor(Color.WHITE);Matrix matrix=new Matrix();matrix.setScale((float)width/pw,(float)height/ph);
                            page.render(bitmap,null,matrix,PdfRenderer.Page.RENDER_MODE_FOR_DISPLAY);
                            ByteArrayOutputStream jpg=new ByteArrayOutputStream();
                            if(!bitmap.compress(Bitmap.CompressFormat.JPEG,q,jpg))throw new IOException("JPEG failed.");
                            writer.page(jpg.toByteArray(),width,height,pw,ph);
                        }finally{bitmap.recycle();}
                    }
                }
                byte[] data=writer.finish();
                File check=File.createTempFile("validate-",".pdf",work);
                try{try(FileOutputStream out=new FileOutputStream(check)){out.write(data);}
                    try(PdfRenderer renderer=new PdfRenderer(ParcelFileDescriptor.open(check,ParcelFileDescriptor.MODE_READ_ONLY))){
                        if(renderer.getPageCount()!=selected.size())throw new IOException("Output validation failed.");
                    }
                }finally{check.delete();}
                runOnUiThread(()->{if(isDestroyed())return;
                    if(smaller&&data.length>=original){report("No smaller result. Try lower resolution or JPEG quality.");return;}
                    output=data;report(selected.size()+" pages · output "+size(data.length)+" · source total "+size(original)+". Ready to save.");
                });
            }catch(Exception e){runOnUiThread(()->report("Processing failed: "+e.getMessage()));}
            catch(OutOfMemoryError e){runOnUiThread(()->report("Not enough memory. Reduce page count or resolution."));}
        });
    }
    @Override protected void onDestroy(){
        File dir=work;worker.execute(()->{File[] files=dir.listFiles();if(files!=null)for(File f:files)f.delete();dir.delete();});worker.shutdown();super.onDestroy();
    }
}
