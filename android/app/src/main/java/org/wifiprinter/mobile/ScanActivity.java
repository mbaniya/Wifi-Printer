package org.wifiprinter.mobile;

import android.app.Activity;
import android.content.*;
import android.graphics.*;
import android.media.ExifInterface;
import android.net.Uri;
import android.os.*;
import android.view.*;
import android.widget.*;
import java.io.*;
import java.util.*;
import java.util.concurrent.*;

public class ScanActivity extends Activity {
    private static final int PICK=61,CAMERA=62,SAVE=63;
    private final ExecutorService worker=Executors.newSingleThreadExecutor();
    private final ArrayList<ScanPage> pages=new ArrayList<>();
    private Bitmap original;private CropView crop;private TextView status;private Spinner filter;
    private Button choose,camera,reset,accept,remove,savePdf,saveJpeg,review,librarySave,libraryOpen;
    private TextView title;
    private LinearLayout adjust,captureActions,library;
    private File capture;private byte[] output;private boolean busy;
    private static final class ScanPage{
        final byte[] jpeg;final int w,h;ScanPage(byte[] jpeg,int w,int h){this.jpeg=jpeg;this.w=w;this.h=h;}
    }
    @Override public void onCreate(Bundle state){
        super.onCreate(state);
        LinearLayout form=new LinearLayout(this);form.setOrientation(LinearLayout.VERTICAL);int p=(int)(16*getResources().getDisplayMetrics().density);form.setPadding(p,p,p,p);
        ScrollView scroll=new ScrollView(this);scroll.addView(form);setContentView(scroll);
        if(Build.VERSION.SDK_INT>=35)form.setOnApplyWindowInsetsListener((view,insets)->{
            Insets edge=insets.getInsets(WindowInsets.Type.systemBars()|WindowInsets.Type.displayCutout());
            view.setPadding(p+edge.left,p+edge.top,p+edge.right,p+edge.bottom);return insets;
        });
        if(Build.VERSION.SDK_INT>=30){
            WindowInsetsController bars=getWindow().getInsetsController();
            if(bars!=null)bars.setSystemBarsAppearance(0,WindowInsetsController.APPEARANCE_LIGHT_STATUS_BARS);
        }
        form.setBackgroundColor(0xff0a1528);scroll.setBackgroundColor(0xff0a1528);
        title=new TextView(this);title.setTextColor(Color.WHITE);title.setTextSize(23);title.setTypeface(Typeface.DEFAULT_BOLD);LinearLayout header=new LinearLayout(this);form.addView(header);
        Button back=button(header,"‹",this::onBackPressed);back.setContentDescription("Back");back.setTextSize(25);
        header.addView(title,new LinearLayout.LayoutParams(0,-2,3));
        title.setGravity(android.view.Gravity.CENTER);title.setTextSize(20);
        reset=button(header,"Reset",()->crop.reset());reset.setTextSize(12);reset.setPadding(0,0,0,0);
        captureActions=new LinearLayout(this);form.addView(captureActions);
        choose=button(captureActions,"Choose photo",()->{Intent i=new Intent(Intent.ACTION_OPEN_DOCUMENT);i.setType("image/*");i.addCategory(Intent.CATEGORY_OPENABLE);startActivityForResult(i,PICK);});
        camera=button(captureActions,"Take photo",this::capture);
        crop=new CropView(this);
        form.addView(crop,new LinearLayout.LayoutParams(-1,(int)(Math.max(290,getResources().getConfiguration().screenHeightDp-280)*getResources().getDisplayMetrics().density)));
        status=new TextView(this);status.setGravity(android.view.Gravity.CENTER);status.setTextColor(0xffdeebff);status.setPadding(0,p,0,p);form.addView(status);
        status.setText("Take a photo or choose one to adjust its edges.");
        adjust=new LinearLayout(this);form.addView(adjust);
        button(adjust,"Retake",this::capture);
        button(adjust,"Rotate",this::rotateImage);
        accept=button(adjust,"Done",this::add);

        filter=new Spinner(this);filter.setBackgroundColor((getResources().getConfiguration().uiMode&48)==32?0xff203450:0xffdbe9ff);
        filter.setAdapter(new ArrayAdapter<String>(this,android.R.layout.simple_spinner_dropdown_item,new String[]{"Original","Grayscale","Black and white"}));form.addView(filter);
        library=new LinearLayout(this);library.setOrientation(LinearLayout.VERTICAL);form.addView(library);
        remove=button(library,"Remove last page",()->{if(!pages.isEmpty())pages.remove(pages.size()-1);message(pages.size()+" saved in session.");});
        review=button(library,"Review and reorder pages",this::review);
        librarySave=button(library,"Save session to local library",this::saveLibrary);
        libraryOpen=button(library,"Open local scan library",this::openLibrary);
        savePdf=button(library,"Export scan PDF",()->export(true));
        saveJpeg=button(library,"Export last page JPEG",()->export(false));

        if((getApplicationInfo().flags & android.content.pm.ApplicationInfo.FLAG_DEBUGGABLE)!=0 && getIntent().getBooleanExtra("sampleCrop",false)){
            original=Bitmap.createBitmap(680,880,Bitmap.Config.ARGB_8888);
            Canvas canvas=new Canvas(original);canvas.drawColor(0xff936745);
            Paint brush=new Paint(Paint.ANTI_ALIAS_FLAG);brush.setColor(Color.WHITE);canvas.drawRect(68,88,612,792,brush);
            brush.setTextSize(42);brush.setColor(Color.BLACK);canvas.drawText("INVOICE",124,156,brush);
            brush.setColor(Color.LTGRAY);for(int i=0;i<8;i++)canvas.drawRect(124,280+48*i,544,290+48*i,brush);
            crop.setImage(original,new float[]{.1f,.1f,.9f,.1f,.9f,.9f,.1f,.9f});
            status.setText("Drag the corners to fit the page");
        }
        if(state!=null&&state.containsKey("capture"))capture=new File(new File(getCacheDir(),"camera"),state.getString("capture"));
        controls();
    }
    @Override public void onBackPressed(){
        if(busy)return;
        if(original==null){super.onBackPressed();return;}
        new android.app.AlertDialog.Builder(this).setTitle("Discard this crop?").setNegativeButton("Keep editing",null)
            .setPositiveButton("Discard",(d,w)->{crop.setImage(null,null);original.recycle();original=null;message("Choose another page.");}).show();
    }
    private void rotateImage(){
        if(original==null||busy)return;
        Matrix matrix=new Matrix();matrix.postRotate(90);
        try{
            Bitmap rotated=Bitmap.createBitmap(original,0,0,original.getWidth(),original.getHeight(),matrix,true);
            float[] next=new float[8];
            for(int i=0;i<4;i++){
                int j=(i+1)%4;
                next[j*2]=1-crop.points[2*i+1];next[j*2+1]=crop.points[2*i];
            }
            if(rotated!=original)original.recycle();original=rotated;crop.setImage(rotated,next);
        }catch(OutOfMemoryError e){message("Try a smaller photo.");}
    }
    private Button button(LinearLayout l,String title,Runnable action){Button b=new Button(this);b.setText(title);b.setAllCaps(false);b.setTextColor(0xffeff6ff);
        b.setBackgroundTintList(android.content.res.ColorStateList.valueOf(title.equals("Done")?0xff065bec:0xff203450));
        if(l.getOrientation()==LinearLayout.HORIZONTAL)l.addView(b,new LinearLayout.LayoutParams(0,-2,1));else l.addView(b);b.setOnClickListener(v->action.run());return b;}
    private void controls(){
        boolean editing=original!=null;
        title.setText(editing?"Adjust edges":"Camera Scan");
        for(View v:new View[]{crop,adjust,filter,reset})v.setVisibility(editing?View.VISIBLE:View.GONE);
        for(View v:new View[]{library,captureActions})v.setVisibility(editing?View.GONE:View.VISIBLE);
        for(View v:new View[]{savePdf,saveJpeg,review,remove,librarySave})v.setVisibility(pages.isEmpty()?View.GONE:View.VISIBLE);
        for(int i=0;i<adjust.getChildCount();i++)adjust.getChildAt(i).setEnabled(!busy);
        choose.setEnabled(!busy&&pages.size()<10);camera.setEnabled(!busy&&pages.size()<10);crop.setEnabled(!busy);reset.setEnabled(!busy&&original!=null);accept.setEnabled(!busy&&original!=null&&pages.size()<10);filter.setEnabled(!busy);remove.setEnabled(!busy&&!pages.isEmpty());savePdf.setEnabled(!busy&&!pages.isEmpty());saveJpeg.setEnabled(!busy&&!pages.isEmpty());review.setEnabled(!busy&&!pages.isEmpty());librarySave.setEnabled(!busy&&!pages.isEmpty());libraryOpen.setEnabled(!busy);}
    private void message(String s){if(isDestroyed())return;busy=false;status.setText(s);controls();}
    private void capture(){
        try{
            File dir=new File(getCacheDir(),"camera");dir.mkdirs();capture=File.createTempFile("scan-",".jpg",dir);
            Uri uri=androidx.core.content.FileProvider.getUriForFile(this,getPackageName()+".capture",capture);
            Intent i=new Intent(android.provider.MediaStore.ACTION_IMAGE_CAPTURE);i.putExtra(android.provider.MediaStore.EXTRA_OUTPUT,uri);
            i.setClipData(ClipData.newRawUri("scan",uri));i.addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION|Intent.FLAG_GRANT_WRITE_URI_PERMISSION);
            startActivityForResult(i,CAMERA);
        }catch(Exception e){if(capture!=null)capture.delete();capture=null;message("Camera unavailable. Choose a photo instead.");}
    }
    @Override protected void onSaveInstanceState(Bundle b){if(capture!=null)b.putString("capture",capture.getName());super.onSaveInstanceState(b);}
    @Override protected void onActivityResult(int request,int code,Intent data){
        super.onActivityResult(request,code,data);
        if(request==CAMERA){
            File file=capture;capture=null;if(file==null)return;
            if(code!=RESULT_OK){file.delete();return;}
            load(Uri.fromFile(file),file);return;
        }
        if(code!=RESULT_OK||data==null||data.getData()==null)return;
        if(request==PICK)load(data.getData(),null);
        else if(request==SAVE&&output!=null){
            final Uri uri=data.getData();final byte[] bytes=output;output=null;busy=true;controls();
            worker.execute(()->{try(OutputStream out=getContentResolver().openOutputStream(uri,"w")){
                if(out==null)throw new IOException("Cannot create file.");out.write(bytes);out.flush();runOnUiThread(()->message("Exported. Originals unchanged."));
            }catch(Exception e){runOnUiThread(()->message("Export failed: "+e.getMessage()));}});
        }
    }
    private void load(Uri uri,File temp){
        if(busy){if(temp!=null)temp.delete();return;}
        busy=true;controls();status.setText("Detecting document…");
        worker.execute(()->{
            try(InputStream in=getContentResolver().openInputStream(uri)){
                if(in==null)throw new IOException("Cannot open photo.");
                byte[] data=Transport.read(in,32*1024*1024);
                Bitmap b=decode(data);float[] guessed=guess(b);
                runOnUiThread(()->{
                    if(isDestroyed()){b.recycle();return;}
                    if(original!=null)original.recycle();original=b;crop.setImage(b,guessed);
                    message(guessed==null?"No confident bright-paper boundary. Drag the four corners manually.":"Suggested paper corners. Review and adjust all four.");
                });
            }catch(Exception e){runOnUiThread(()->message("Cannot open photo: "+e.getMessage()));}
            catch(OutOfMemoryError e){runOnUiThread(()->message("Photo too large."));}
            finally{if(temp!=null)temp.delete();}
        });
    }
    static Bitmap decode(byte[] bytes)throws IOException{
        BitmapFactory.Options options=new BitmapFactory.Options();options.inJustDecodeBounds=true;BitmapFactory.decodeByteArray(bytes,0,bytes.length,options);
        if(options.outWidth<1||options.outHeight<1)throw new IOException("Invalid image.");
        options.inSampleSize=1;while(Math.max(options.outWidth,options.outHeight)/options.inSampleSize>3000)options.inSampleSize*=2;
        options.inJustDecodeBounds=false;Bitmap image=BitmapFactory.decodeByteArray(bytes,0,bytes.length,options);if(image==null)throw new IOException("Decode failed.");
        Matrix m=new Matrix();int orientation=1;
        try{orientation=new ExifInterface(new ByteArrayInputStream(bytes)).getAttributeInt(ExifInterface.TAG_ORIENTATION,1);}catch(IOException ignored){}
        switch(orientation){case 2:m.setScale(-1,1);break;case 3:m.setRotate(180);break;case 4:m.setScale(1,-1);break;case 5:m.setRotate(90);m.postScale(-1,1);break;case 6:m.setRotate(90);break;case 7:m.setRotate(-90);m.postScale(-1,1);break;case 8:m.setRotate(-90);break;}
        Bitmap rotated=Bitmap.createBitmap(image,0,0,image.getWidth(),image.getHeight(),m,true);if(rotated!=image)image.recycle();return rotated;
    }
    // Conservative heuristic, not a general document segmentation model.
    private static float[] guess(Bitmap src){
        int w=160,h=Math.max(24,Math.round(160f*src.getHeight()/src.getWidth()));h=Math.min(240,h);
        Bitmap small=Bitmap.createScaledBitmap(src,w,h,true);
        try{
            int[] rgb=new int[w*h];small.getPixels(rgb,0,w,0,0,w,h);int total=0;
            for(int p:rgb)total+=(Color.red(p)*77+Color.green(p)*150+Color.blue(p)*29)>>8;
            int threshold=Math.max(155,Math.min(230,total/rgb.length+32)),count=0;
            float[] best=new float[]{Float.POSITIVE_INFINITY,Float.NEGATIVE_INFINITY,Float.NEGATIVE_INFINITY,Float.POSITIVE_INFINITY};
            float[] pts=new float[8];
            for(int y=2;y<h-2;y++)for(int x=2;x<w-2;x++){
                int p=rgb[y*w+x],v=(Color.red(p)*77+Color.green(p)*150+Color.blue(p)*29)>>8;
                if(v<threshold)continue;count++;
                float nx=(float)x/(w-1),ny=(float)y/(h-1),sum=nx+ny,diff=nx-ny;
                if(sum<best[0]){best[0]=sum;pts[0]=nx;pts[1]=ny;}
                if(diff>best[1]){best[1]=diff;pts[2]=nx;pts[3]=ny;}
                if(sum>best[2]){best[2]=sum;pts[4]=nx;pts[5]=ny;}
                if(diff<best[3]){best[3]=diff;pts[6]=nx;pts[7]=ny;}
            }
            return count>rgb.length/7&&count<rgb.length*0.85&&valid(pts)?pts:null;
        }finally{if(small!=src)small.recycle();}
    }
    private static boolean valid(float[] p){
        float area=0;
        for(int i=0;i<4;i++){int j=(i+1)%4,k=(i+2)%4;float ax=p[2*j]-p[2*i],ay=p[2*j+1]-p[2*i+1],bx=p[2*k]-p[2*j],by=p[2*k+1]-p[2*j+1];if(ax*by-ay*bx<=0.005f)return false;area+=p[2*i]*p[2*j+1]-p[2*j]*p[2*i+1];}
        return area>0.12f;
    }
    private void add(){
        if(busy||original==null||pages.size()>=10)return;
        float[] normalized=crop.points.clone();if(!valid(normalized)){message("Corners must form a non-crossing quadrilateral.");return;}
        final Bitmap image=original;final int mode=filter.getSelectedItemPosition();busy=true;controls();status.setText("Correcting perspective…");
        worker.execute(()->{
            Bitmap corrected=null;
            try{
                float[] source=normalized.clone();for(int i=0;i<4;i++){source[i*2]*=image.getWidth();source[i*2+1]*=image.getHeight();}
                float w=Math.max(distance(source,0,1),distance(source,2,3)),h=Math.max(distance(source,1,2),distance(source,3,0));
                float scale=Math.min(1f,2200/Math.max(w,h));int width=Math.max(1,Math.round(w*scale)),height=Math.max(1,Math.round(h*scale));
                float[] destination={0,0,width,0,width,height,0,height};Matrix perspective=new Matrix();
                if(!perspective.setPolyToPoly(source,0,destination,0,4))throw new IOException("Invalid perspective.");
                corrected=Bitmap.createBitmap(width,height,Bitmap.Config.ARGB_8888);Canvas canvas=new Canvas(corrected);canvas.drawColor(Color.WHITE);
                Paint paint=new Paint(Paint.FILTER_BITMAP_FLAG);if(mode>0){ColorMatrix gray=new ColorMatrix();gray.setSaturation(0);paint.setColorFilter(new ColorMatrixColorFilter(gray));}
                canvas.drawBitmap(image,perspective,paint);
                if(mode==2){int[] row=new int[width];for(int y=0;y<height;y++){corrected.getPixels(row,0,width,0,y,width,1);for(int x=0;x<width;x++)row[x]=Color.red(row[x])<150?Color.BLACK:Color.WHITE;corrected.setPixels(row,0,width,0,y,width,1);}}
                ByteArrayOutputStream jpg=new ByteArrayOutputStream();if(!corrected.compress(Bitmap.CompressFormat.JPEG,85,jpg))throw new IOException("Encoding failed.");
                ScanPage page=new ScanPage(jpg.toByteArray(),width,height);
                runOnUiThread(()->{if(isDestroyed())return;pages.add(page);original=null;crop.setImage(null,null);image.recycle();message(pages.size()+" page(s) ready. Add another or export.");});
            }catch(Exception e){runOnUiThread(()->message("Crop failed: "+e.getMessage()));}
            catch(OutOfMemoryError e){runOnUiThread(()->message("Not enough memory."));}
            finally{if(corrected!=null)corrected.recycle();}
        });
    }
    private static float distance(float[] p,int a,int b){return (float)Math.hypot(p[a*2]-p[b*2],p[a*2+1]-p[b*2+1]);}
    private byte[] scanPdf(List<ScanPage> snapshot)throws IOException{
        RasterPdf writer=new RasterPdf(snapshot.size());for(ScanPage page:snapshot){
            float ratio=842f/Math.max(page.w,page.h);writer.page(page.jpeg,page.w,page.h,Math.max(1,Math.round(page.w*ratio)),Math.max(1,Math.round(page.h*ratio)));
        }return writer.finish();
    }
    private void review(){
        if(busy||pages.isEmpty())return;
        String[] labels=new String[pages.size()];for(int i=0;i<labels.length;i++)labels[i]="Page "+(i+1);
        new android.app.AlertDialog.Builder(this).setTitle("Review scan pages").setItems(labels,(d,index)->{
            ScanPage page=pages.get(index);Bitmap image=BitmapFactory.decodeByteArray(page.jpeg,0,page.jpeg.length);
            LinearLayout panel=new LinearLayout(this);panel.setOrientation(LinearLayout.VERTICAL);ImageView preview=new ImageView(this);preview.setImageBitmap(image);preview.setAdjustViewBounds(true);panel.addView(preview,new LinearLayout.LayoutParams(-1,450));
            button(panel,"Move earlier",()->{if(index>0)Collections.swap(pages,index,index-1);message("Page order updated.");});
            button(panel,"Move later",()->{if(index+1<pages.size())Collections.swap(pages,index,index+1);message("Page order updated.");});
            android.app.AlertDialog dialog=new android.app.AlertDialog.Builder(this).setTitle("Page "+(index+1)).setView(panel).setPositiveButton("Done",null).create();
            // Close after a move so the preview cannot refer to a stale index.
            for(int i=1;i<panel.getChildCount();i++){View child=panel.getChildAt(i);final int offset=i==1?-1:1;child.setOnClickListener(v->{if(index+offset>=0&&index+offset<pages.size())Collections.swap(pages,index,index+offset);dialog.dismiss();message("Page order updated.");});}
            dialog.setOnDismissListener(x->{if(image!=null)image.recycle();});dialog.show();
        }).setNegativeButton("Close",null).show();
    }
    private File library()throws IOException{
        File dir=new File(getFilesDir(),"scans");if(!dir.isDirectory()&&!dir.mkdirs())throw new IOException("Cannot open library.");return dir;
    }
    private void saveLibrary(){
        if(busy||pages.isEmpty())return;List<ScanPage> snapshot=new ArrayList<>(pages);busy=true;controls();status.setText("Saving local copy…");
        worker.execute(()->{
            File temp=null;
            try{
                byte[] data=scanPdf(snapshot);File dir=library();File[] existing=dir.listFiles();long total=0;
                if(existing!=null)for(File f:existing)total+=f.length();
                if(total+data.length>128L*1024*1024)throw new IOException("Library limit: 128 MB. Delete older scans.");
                File target=new File(dir,"Scan-"+System.currentTimeMillis()+"-"+UUID.randomUUID()+".pdf");
                temp=File.createTempFile("scan-",".tmp",dir);try(FileOutputStream out=new FileOutputStream(temp)){out.write(data);out.getFD().sync();}
                if(!temp.renameTo(target))throw new IOException("Could not save scan.");
                runOnUiThread(()->message("Saved "+snapshot.size()+" pages in private local library."));
            }catch(Exception e){runOnUiThread(()->message("Save failed: "+e.getMessage()));}
            finally{if(temp!=null)temp.delete();}
        });
    }
    private void openLibrary(){
        if(busy)return;
        try{
            File[] files=library().listFiles((d,n)->n.endsWith(".pdf"));
            if(files==null||files.length==0){message("No saved scans.");return;}
            Arrays.sort(files,(a,b)->Long.compare(b.lastModified(),a.lastModified()));
            String[] labels=new String[files.length];for(int i=0;i<files.length;i++)labels[i]=java.text.DateFormat.getDateTimeInstance().format(new Date(files[i].lastModified()))+" · "+android.text.format.Formatter.formatFileSize(this,files[i].length());
            new android.app.AlertDialog.Builder(this).setTitle("Local scan library").setItems(labels,(d,index)->{
                File file=files[index];new android.app.AlertDialog.Builder(this).setTitle(labels[index])
                    .setNegativeButton("Close",null).setNeutralButton("Delete",(x,y)->new android.app.AlertDialog.Builder(this).setTitle("Delete saved scan?").setNegativeButton("Cancel",null).setPositiveButton("Delete",(a,b)->message(file.delete()?"Deleted.":"Delete failed.")).show())
                    .setPositiveButton("Export",(x,y)->{
                        busy=true;controls();worker.execute(()->{try(FileInputStream in=new FileInputStream(file)){
                            byte[] data=Transport.read(in,RasterPdf.LIMIT);
                            runOnUiThread(()->{if(isDestroyed())return;output=data;busy=false;controls();Intent i=new Intent(Intent.ACTION_CREATE_DOCUMENT);i.setType("application/pdf");i.addCategory(Intent.CATEGORY_OPENABLE);i.putExtra(Intent.EXTRA_TITLE,"Scan.pdf");startActivityForResult(i,SAVE);});
                        }catch(Exception e){runOnUiThread(()->message("Cannot open scan: "+e.getMessage()));}});
                    }).show();
            }).setNegativeButton("Close",null).show();
        }catch(Exception e){message(e.getMessage());}
    }
    private void export(boolean pdf){
        if(busy||pages.isEmpty())return;busy=true;controls();List<ScanPage> snapshot=new ArrayList<>(pages);
        worker.execute(()->{
            try{
                byte[] result;
                if(pdf){RasterPdf writer=new RasterPdf(snapshot.size());for(ScanPage page:snapshot){
                    float ratio=842f/Math.max(page.w,page.h);writer.page(page.jpeg,page.w,page.h,Math.max(1,Math.round(page.w*ratio)),Math.max(1,Math.round(page.h*ratio)));
                }result=writer.finish();}else result=snapshot.get(snapshot.size()-1).jpeg;
                runOnUiThread(()->{if(isDestroyed())return;output=result;busy=false;controls();Intent i=new Intent(Intent.ACTION_CREATE_DOCUMENT);i.setType(pdf?"application/pdf":"image/jpeg");i.addCategory(Intent.CATEGORY_OPENABLE);i.putExtra(Intent.EXTRA_TITLE,pdf?"Scan.pdf":"Scan.jpg");startActivityForResult(i,SAVE);});
            }catch(Exception e){runOnUiThread(()->message("Export failed: "+e.getMessage()));}
        });
    }
    private static final class CropView extends View{
        Bitmap image;float[] points;final Paint paint=new Paint(Paint.ANTI_ALIAS_FLAG|Paint.FILTER_BITMAP_FLAG);final RectF box=new RectF();int moving=-1;
        CropView(Context c){super(c);setContentDescription("Document crop. Drag four corner handles.");reset();}
        void reset(){points=new float[]{0,0,1,0,1,1,0,1};invalidate();}
        void setImage(Bitmap b,float[] p){image=b;reset();if(p!=null)points=p.clone();invalidate();}
        @Override protected void onDraw(Canvas c){super.onDraw(c);c.drawColor(Color.rgb(12,24,40));if(image==null)return;
            float scale=Math.min((float)getWidth()/image.getWidth(),(float)getHeight()/image.getHeight());float w=image.getWidth()*scale,h=image.getHeight()*scale;
            box.set((getWidth()-w)/2,(getHeight()-h)/2,(getWidth()+w)/2,(getHeight()+h)/2);paint.setColor(Color.WHITE);paint.setStyle(Paint.Style.FILL);c.drawBitmap(image,null,box,paint);
            Path path=new Path();for(int i=0;i<4;i++){float x=box.left+points[i*2]*box.width(),y=box.top+points[i*2+1]*box.height();if(i==0)path.moveTo(x,y);else path.lineTo(x,y);}path.close();
            paint.setColor(Color.rgb(40,209,255));paint.setStyle(Paint.Style.STROKE);paint.setStrokeWidth(4);c.drawPath(path,paint);paint.setStyle(Paint.Style.FILL);
            for(int i=0;i<4;i++){
                float x=box.left+points[i*2]*box.width(),y=box.top+points[i*2+1]*box.height();
                float density=getResources().getDisplayMetrics().density;
                paint.setColor(Color.CYAN);c.drawCircle(x,y,9*density,paint);
                paint.setColor(Color.WHITE);c.drawCircle(x,y,6*density,paint);
            }
            if(moving>=0){
                float x=box.left+points[2*moving]*box.width(),y=box.top+points[2*moving+1]*box.height();
                float r=Math.min(getWidth()/5f,57*getResources().getDisplayMetrics().density);
                float cx=x<getWidth()/2f?getWidth()-r-10:r+10,cy=r+10;
                Path lens=new Path();lens.addCircle(cx,cy,r,Path.Direction.CW);
                c.save();c.clipPath(lens);c.drawColor(Color.DKGRAY);
                c.translate(cx,cy);c.scale(2.8f,2.8f);c.translate(-x,-y);c.drawBitmap(image,null,box,paint);c.restore();
                paint.setStyle(Paint.Style.STROKE);paint.setStrokeWidth(5);paint.setColor(Color.WHITE);c.drawCircle(cx,cy,r,paint);
                paint.setColor(Color.CYAN);c.drawLine(cx-r/4,cy,cx+r/4,cy,paint);c.drawLine(cx,cy-r/4,cx,cy+r/4,paint);
            }
        }
        @Override public boolean onTouchEvent(android.view.MotionEvent e){
            if(!isEnabled()||image==null||box.width()<=0)return false;
            float x=e.getX(),y=e.getY();
            if(e.getAction()==MotionEvent.ACTION_DOWN){double best=Double.MAX_VALUE;for(int i=0;i<4;i++){double d=Math.hypot(x-box.left-points[i*2]*box.width(),y-box.top-points[i*2+1]*box.height());if(d<best){best=d;moving=i;}}getParent().requestDisallowInterceptTouchEvent(true);invalidate();return true;}
            if(e.getAction()==MotionEvent.ACTION_MOVE&&moving>=0){points[moving*2]=Math.max(0,Math.min(1,(x-box.left)/box.width()));points[moving*2+1]=Math.max(0,Math.min(1,(y-box.top)/box.height()));invalidate();return true;}
            if(e.getAction()==MotionEvent.ACTION_UP||e.getAction()==MotionEvent.ACTION_CANCEL){moving=-1;invalidate();getParent().requestDisallowInterceptTouchEvent(false);return true;}return true;
        }
    }
    @Override protected void onDestroy(){worker.shutdown();super.onDestroy();}
}

