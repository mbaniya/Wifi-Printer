package org.wifiprinter.mobile;
import android.app.*;
import android.os.*;
import android.content.*;
import android.graphics.*;
import android.graphics.pdf.*;
import android.net.Uri;
import android.net.nsd.*;
import android.print.*;
import android.view.*;
import android.widget.*;
import java.io.*;
import java.util.*;
import java.util.concurrent.*;

public class MainActivity extends Activity {
    LinearLayout root, home, settings, jobs; TextView status,filename,history; ImageView preview;
    EditText host,port,path,user,password,copies,range; Spinner protocol,driver; CheckBox consent,remember,show,fit;
    byte[] input; String name="Test page"; boolean pdf; int pages=1, previewIndex=0; File source;
    final ExecutorService executor=Executors.newSingleThreadExecutor();
    boolean busy=false,loading=false; String credentialEndpoint="";
    final List<NsdManager.DiscoveryListener> listeners=new ArrayList<>();
    @Override public void onCreate(Bundle b){super.onCreate(b);
        root=new LinearLayout(this);root.setOrientation(1);root.setPadding(20,20,20,20);
        TextView title=new TextView(this);title.setText("WiFi Printer");title.setTextSize(26);root.addView(title);
        LinearLayout tabs=new LinearLayout(this);root.addView(tabs);
        home=column();settings=column();jobs=column();
        for(String t:new String[]{"Home","Printers","Jobs"}){Button x=new Button(this);x.setText(t);tabs.addView(x,new LinearLayout.LayoutParams(0,-2,1));x.setOnClickListener(v->tab(t));}
        ScrollView scroll=new ScrollView(this);LinearLayout content=column();content.addView(home);content.addView(settings);content.addView(jobs);scroll.addView(content);root.addView(scroll,new LinearLayout.LayoutParams(-1,0,1));setContentView(root);
        status=label(home,"Choose a document or configure a printer.");filename=label(home,name);
        button(home,"Choose PDF or photo",()->{Intent i=new Intent(Intent.ACTION_OPEN_DOCUMENT);i.setType("*/*");i.putExtra(Intent.EXTRA_MIME_TYPES,new String[]{"application/pdf","image/*"});i.addCategory(Intent.CATEGORY_OPENABLE);startActivityForResult(i,1);});
        button(home,"Use test page",()->{input=null;name="Test page";pdf=false;pages=1;previewIndex=0;updatePreview();});
        preview=new ImageView(this);preview.setAdjustViewBounds(true);home.addView(preview,new LinearLayout.LayoutParams(-1,600));
        button(home,"Previous page",()->{if(previewIndex>0){previewIndex--;updatePreview();}});
        button(home,"Next page",()->{if(previewIndex+1<pages){previewIndex++;updatePreview();}});
        range=field(home,"Pages (e.g. 1,3-5; blank = all)","");copies=field(home,"Copies","1");copies.setInputType(2);
        fit=new CheckBox(this);fit.setText("Enlarge PDF content");fit.setChecked(true);home.addView(fit);fit.setOnCheckedChangeListener((v,c)->updatePreview());
        button(home,"Print via configured printer",()->submit(true,false));button(home,"Android system printing",this::systemPrint);
        host=field(settings,"Local printer / router IP or hostname","");port=field(settings,"Port","631");port.setInputType(2);
        path=field(settings,"Queue path / LPD queue","/ipp/print");protocol=spinner(settings,new String[]{"IPP","IPPS","RAW 9100","LPR / LPD"});
        driver=spinner(settings,new String[]{"Direct PDF","Brother raster (CUPS raw)","Brother raster (binary)","PCL 5 monochrome","PostScript","Choose driver"});driver.setSelection(5);
        user=field(settings,"Printer username","");password=field(settings,"Printer password","");password.setInputType(129);
        show=new CheckBox(this);show.setText("Show password");settings.addView(show);show.setOnCheckedChangeListener((v,c)->password.setInputType(c?145:129));
        remember=new CheckBox(this);remember.setText("Remember password securely");settings.addView(remember);
        consent=new CheckBox(this);consent.setText("Allow unencrypted connection on trusted Wi-Fi");settings.addView(consent);
        button(settings,"Save settings",this::save);button(settings,"Check connection",()->submit(false,false));button(settings,"Find shared CUPS queues",()->submit(false,true));
        button(settings,"Discover advertised printers",this::discover);
        history=label(jobs,getPreferences(0).getString("jobs","No jobs"));button(jobs,"Clear history",()->{getPreferences(0).edit().remove("jobs").apply();history.setText("No jobs");});
        restore();
        android.text.TextWatcher watcher=new android.text.TextWatcher(){public void beforeTextChanged(CharSequence s,int st,int c,int a){}public void onTextChanged(CharSequence s,int st,int before,int count){if(!loading&&!credentialEndpoint.equals(endpoint())){password.setText("");credentialEndpoint=endpoint();consent.setChecked(false);}}public void afterTextChanged(android.text.Editable e){}};
        for(EditText f:new EditText[]{host,port,path,user})f.addTextChangedListener(watcher);
        protocol.setOnItemSelectedListener(new android.widget.AdapterView.OnItemSelectedListener(){public void onNothingSelected(AdapterView<?> p){}public void onItemSelected(AdapterView<?> p,View v,int pos,long id){if(!loading&&!credentialEndpoint.equals(endpoint())){password.setText("");consent.setChecked(false);credentialEndpoint=endpoint();}}});
        tab("Home");updatePreview();handleShare(getIntent());
    }
    LinearLayout column(){LinearLayout l=new LinearLayout(this);l.setOrientation(1);return l;}
    TextView label(LinearLayout l,String s){TextView v=new TextView(this);v.setText(s);v.setPadding(0,10,0,10);l.addView(v);return v;}
    EditText field(LinearLayout l,String hint,String value){EditText v=new EditText(this);v.setSingleLine(true);v.setHint(hint);v.setText(value);l.addView(v);return v;}
    Spinner spinner(LinearLayout l,String[] options){Spinner s=new Spinner(this);s.setAdapter(new ArrayAdapter<String>(this,android.R.layout.simple_spinner_dropdown_item,options));l.addView(s);return s;}
    void button(LinearLayout l,String text,Runnable r){Button b=new Button(this);b.setText(text);l.addView(b);b.setOnClickListener(v->r.run());}
    void tab(String t){home.setVisibility(t.equals("Home")?View.VISIBLE:View.GONE);settings.setVisibility(t.equals("Printers")?View.VISIBLE:View.GONE);jobs.setVisibility(t.equals("Jobs")?View.VISIBLE:View.GONE);}
    String val(EditText t){return t.getText().toString().trim();}String endpoint(){return val(host)+"|"+val(port)+"|"+val(path)+"|"+protocol.getSelectedItemPosition()+"|"+val(user);}
    void restore(){loading=true;android.content.SharedPreferences p=getPreferences(0);host.setText(p.getString("host",""));port.setText(p.getString("port","631"));path.setText(p.getString("path","/ipp/print"));user.setText(p.getString("user",""));protocol.setSelection(p.getInt("protocol",0));driver.setSelection(p.getInt("driver",5));credentialEndpoint=endpoint();String saved=Secrets.load(this,endpoint());password.setText(saved);remember.setChecked(!saved.isEmpty());loading=false;}
    void save(){try{getPreferences(0).edit().putString("host",val(host)).putString("port",val(port)).putString("path",val(path)).putString("user",val(user)).putInt("protocol",protocol.getSelectedItemPosition()).putInt("driver",driver.getSelectedItemPosition()).apply();if(remember.isChecked())Secrets.save(this,endpoint(),password.getText().toString());else Secrets.clear(this);toast("Saved locally");}catch(Exception e){toast(e.getMessage());}}
    void toast(String s){Toast.makeText(this,s==null?"Error":s,Toast.LENGTH_LONG).show();}
    @Override protected void onActivityResult(int r,int c,Intent i){super.onActivityResult(r,c,i);if(r==1&&c==RESULT_OK&&i!=null)load(i.getData());}
    void handleShare(Intent i){if(Intent.ACTION_SEND.equals(i.getAction())){Uri u=i.getParcelableExtra(Intent.EXTRA_STREAM);if(u!=null)load(u);}}
    void load(Uri u){try(InputStream in=getContentResolver().openInputStream(u)){if(in==null)throw new IOException("Cannot open file");input=Transport.read(in,32*1024*1024);name="Document";try(android.database.Cursor c=getContentResolver().query(u,null,null,null,null)){if(c!=null&&c.moveToFirst()){int n=c.getColumnIndex(android.provider.OpenableColumns.DISPLAY_NAME);if(n>=0)name=c.getString(n);}}pdf=input.length>=5&&new String(input,0,5,java.nio.charset.StandardCharsets.US_ASCII).equals("%PDF-");
        if(source!=null)source.delete();source=File.createTempFile("doc",".tmp",getCacheDir());try(FileOutputStream o=new FileOutputStream(source)){o.write(input);}
        pages=1;if(pdf){try(PdfRenderer r=new PdfRenderer(ParcelFileDescriptor.open(source,ParcelFileDescriptor.MODE_READ_ONLY))){pages=r.getPageCount();}}
        if(pages<1||pages>20)throw new IOException("Use 1–20 pages.");
        if(!pdf){BitmapFactory.Options opt=new BitmapFactory.Options();opt.inJustDecodeBounds=true;BitmapFactory.decodeByteArray(input,0,input.length,opt);if(opt.outWidth<1||opt.outHeight<1)throw new IOException("Unsupported image.");}
        previewIndex=0;range.setText("");updatePreview();
    }catch(Exception e){input=null;pdf=false;pages=1;name="Test page";updatePreview();toast(e.getMessage());}}
    Bitmap render(int n,int width,int height,boolean enlarge)throws Exception{
        Bitmap result=Bitmap.createBitmap(width,height,Bitmap.Config.ARGB_8888);result.eraseColor(Color.WHITE);Canvas c=new Canvas(result);Paint p=new Paint(3);int pad=Math.max(8,width/40);
        if(input==null){p.setColor(Color.BLACK);p.setTextSize(width/20f);c.drawText("WiFi Printer — test page",pad,height/6f,p);return result;}
        if(pdf){try(PdfRenderer r=new PdfRenderer(ParcelFileDescriptor.open(source,ParcelFileDescriptor.MODE_READ_ONLY));PdfRenderer.Page page=r.openPage(n)){
            float scale=Math.min((width-2f*pad)/page.getWidth(),(height-2f*pad)/page.getHeight());Matrix m=new Matrix();m.setScale(scale,scale);m.postTranslate((width-page.getWidth()*scale)/2,(height-page.getHeight()*scale)/2);page.render(result,null,m,PdfRenderer.Page.RENDER_MODE_FOR_PRINT);
            if(enlarge){int[] line=new int[width];int left=width,top=height,right=-1,bottom=-1;for(int y=0;y<height;y++){result.getPixels(line,0,width,0,y,width,1);for(int x=0;x<width;x++){int v=line[x];if(Color.red(v)<245||Color.green(v)<245||Color.blue(v)<245){left=Math.min(left,x);right=Math.max(right,x);top=Math.min(top,y);bottom=Math.max(bottom,y);}}}
                if(right>left&&bottom>top){float zoom=Math.min(12f,Math.min((width-2f*pad)/(right-left+1),(height-2f*pad)/(bottom-top+1)));if(zoom>1.12f){result.eraseColor(Color.WHITE);m.postScale(zoom,zoom);m.postTranslate(width/2f-(left+right)*zoom/2f,height/2f-(top+bottom)*zoom/2f);page.render(result,null,m,PdfRenderer.Page.RENDER_MODE_FOR_PRINT);}}}
        }}else{BitmapFactory.Options o=new BitmapFactory.Options();o.inJustDecodeBounds=true;BitmapFactory.decodeByteArray(input,0,input.length,o);o.inSampleSize=1;while(Math.max(o.outWidth,o.outHeight)/o.inSampleSize>4096)o.inSampleSize*=2;o.inJustDecodeBounds=false;Bitmap b=BitmapFactory.decodeByteArray(input,0,input.length,o);if(b==null)throw new IOException("Cannot decode photo");float scale=Math.min((width-2f*pad)/b.getWidth(),(height-2f*pad)/b.getHeight()),w=b.getWidth()*scale,h=b.getHeight()*scale;c.drawBitmap(b,null,new RectF((width-w)/2,(height-h)/2,(width+w)/2,(height+h)/2),p);b.recycle();}
        return result;
    }
    void updatePreview(){filename.setText(name+" • page "+(previewIndex+1)+" of "+pages);try{preview.setImageBitmap(render(previewIndex,420,594,fit.isChecked()));}catch(Exception e){toast(e.getMessage());}}
    int[] selected()throws Exception{TreeSet<Integer> set=new TreeSet<>();String s=val(range);if(s.isEmpty()){for(int i=1;i<=pages;i++)set.add(i);}else for(String part:s.split(",")){String[] a=part.trim().split("-");int start=Integer.parseInt(a[0].trim()),end=a.length==1?start:Integer.parseInt(a[1].trim());if(start<1||end>pages||start>end||a.length>2)throw new IOException("Invalid page range");for(int i=start;i<=end;i++)set.add(i);}if(set.isEmpty())throw new IOException("Select pages");return set.stream().mapToInt(i->i-1).toArray();}
    byte[] encode(int[] selected,int count,int mode,boolean enlarge)throws Exception{
        if(mode==0){PdfDocument out=new PdfDocument();try{int n=0;for(int copy=0;copy<count;copy++)for(int index:selected){PdfDocument.Page p=out.startPage(new PdfDocument.PageInfo.Builder(595,842,++n).create());Bitmap b=render(index,1190,1684,enlarge);p.getCanvas().drawBitmap(b,null,new Rect(0,0,595,842),new Paint(3));out.finishPage(p);b.recycle();}ByteArrayOutputStream bytes=new ByteArrayOutputStream();out.writeTo(bytes);if(bytes.size()>48*1024*1024)throw new IOException("Job too large");return bytes.toByteArray();}finally{out.close();}}
        if(mode==3||mode==4){
            ByteArrayOutputStream out=new ByteArrayOutputStream();
            int w=2412,ht=3408,stride=(w+7)/8;int[] row=new int[w];int[] matrix={0,8,2,10,12,4,14,6,3,11,1,9,15,7,13,5};
            for(int copy=0;copy<count;copy++)for(int index:selected){
                Bitmap b=render(index,w,ht,enlarge);byte[] bits=new byte[stride*ht];
                for(int y=0;y<ht;y++){b.getPixels(row,0,w,0,y,w,1);for(int x=0;x<w;x++){int p=row[x];int gray=(Color.red(p)*77+Color.green(p)*150+Color.blue(p)*29)>>8;if(gray<8+16*matrix[(y&3)*4+(x&3)])bits[y*stride+x/8]|=(byte)(128>>(x&7));}}
                b.recycle();StandardRaster.write(out,bits,w,ht,stride,mode);if(out.size()>48*1024*1024)throw new IOException("Job too large");
            }
            return out.toByteArray();
        }
        File f=File.createTempFile("brother",".prn",getCacheDir());long h=Brother.open(f.getPath());if(h==0)throw new IOException("Cannot open raster encoder");
        try{int w=2412,ht=3408,stride=(w+7)/8;int[] row=new int[w];int[] matrix={0,8,2,10,12,4,14,6,3,11,1,9,15,7,13,5};for(int copy=0;copy<count;copy++)for(int index:selected){Bitmap b=render(index,w,ht,enlarge);byte[] bits=new byte[stride*ht];for(int y=0;y<ht;y++){b.getPixels(row,0,w,0,y,w,1);for(int x=0;x<w;x++){int p=row[x];int gray=(Color.red(p)*77+Color.green(p)*150+Color.blue(p)*29)>>8;if(gray<8+16*matrix[(y&3)*4+(x&3)])bits[y*stride+x/8]|=(byte)(128>>(x&7));}}b.recycle();if(!Brother.page(h,bits,ht,stride,300,false))throw new IOException("Brother encoding failed");if(f.length()>48*1024*1024)throw new IOException("Job too large");}boolean ok=Brother.finish(h);h=0;if(!ok)throw new IOException("Cannot finish job");try(FileInputStream in=new FileInputStream(f)){return Transport.read(in,48*1024*1024);}}finally{if(h!=0)Brother.cancel(h);f.delete();}
    }
    void submit(boolean print,boolean queues){if(busy)return;try{
        String h=val(host),q=val(path),u=val(user),pw=password.getText().toString();int p=Integer.parseInt(val(port)),mode=protocol.getSelectedItemPosition(),lang=driver.getSelectedItemPosition();boolean allow=consent.isChecked(),enlarge=fit.isChecked();if(p<1||p>65535)throw new IOException("Invalid port");
        int[] selection=print?selected():new int[]{0};int count=print?Integer.parseInt(val(copies)):1;if(count<1||count>10||selection.length*count>100)throw new IOException("Choose 1–100 sheets, up to 10 copies.");
        if(print&&lang==5)throw new IOException("Choose a compatible printer language or use system printing.");if(mode>=2&&!u.isEmpty())throw new IOException("RAW/LPR do not support HTTP authentication.");if(queues&&mode>=2)throw new IOException("Select IPP or IPPS to list CUPS queues.");
        if(print){new AlertDialog.Builder(this).setTitle("Print "+(selection.length*count)+" sheets?").setNegativeButton("Cancel",null).setPositiveButton("Print",(d,w)->runJob(h,p,q,u,pw,mode,lang,allow,enlarge,selection,count,true,false)).show();}
        else runJob(h,p,q,u,pw,mode,lang,allow,enlarge,selection,count,false,queues);
    }catch(Exception e){toast(e.getMessage());}}
    void runJob(String h,int p,String q,String u,String pw,int mode,int lang,boolean allow,boolean enlarge,int[] selection,int count,boolean print,boolean queues){busy=true;enable(root,false);status.setText("Working…");String title=name;executor.execute(()->{try{byte[] data=print?encode(selection,count,lang,enlarge):null;String format=lang==0?"application/pdf":lang==1?"application/vnd.cups-raw":lang==3?"application/vnd.hp-PCL":lang==4?"application/postscript":"application/octet-stream";
        if(mode<2){byte[] r=Transport.ipp(h,p,queues?"/":q,mode==1,u,pw,format,data,queues?0x4002:print?2:11,allow);if(queues){String[] found=Transport.queues(r).toArray(new String[0]);runOnUiThread(()->new AlertDialog.Builder(this).setTitle(found.length==0?"No queues advertised":"Choose shared printer").setItems(found,(d,w)->path.setText(found[w])).setPositiveButton("Close",null).show());}}
        else Transport.socket(h,p,q,mode==3,data,allow);
        runOnUiThread(()->done(print?"Sent — check printer":"Connection responded",print,title,selection.length*count));
    }catch(Exception e){runOnUiThread(()->done("Failed: "+e.getMessage()+(print?" — check before retrying":""),print,title,selection.length*count));}});}
    void enable(View view,boolean value){view.setEnabled(value);if(view instanceof ViewGroup){ViewGroup g=(ViewGroup)view;for(int i=0;i<g.getChildCount();i++)enable(g.getChildAt(i),value);}}
    void done(String s,boolean record,String title,int count){busy=false;enable(root,true);status.setText(s);toast(s);if(record){String old=getPreferences(0).getString("jobs","");String now=title+" · "+count+" sheets · "+s+"\n"+old;if(now.length()>10000)now=now.substring(0,10000);getPreferences(0).edit().putString("jobs",now).apply();history.setText(now);}}
    void systemPrint(){if(busy)return;try{int[] a=selected();byte[] data=encode(a,1,0,fit.isChecked());PrintManager pm=(PrintManager)getSystemService(PRINT_SERVICE);pm.print(name,new PrintDocumentAdapter(){
        @Override public void onLayout(PrintAttributes old,PrintAttributes next,CancellationSignal cancel,LayoutResultCallback cb,Bundle extras){if(cancel.isCanceled()){cb.onLayoutCancelled();return;}cb.onLayoutFinished(new PrintDocumentInfo.Builder("WiFi Printer.pdf").setContentType(PrintDocumentInfo.CONTENT_TYPE_DOCUMENT).setPageCount(a.length).build(),true);}
        @Override public void onWrite(PageRange[] requested,ParcelFileDescriptor dest,CancellationSignal cancel,WriteResultCallback cb){try(FileOutputStream o=new FileOutputStream(dest.getFileDescriptor())){if(cancel.isCanceled()){cb.onWriteCancelled();return;}o.write(data);cb.onWriteFinished(new PageRange[]{PageRange.ALL_PAGES});}catch(Exception e){cb.onWriteFailed(e.getMessage());}}
        },null);}catch(Exception e){toast(e.getMessage());}}
    void discover(){stopDiscovery();NsdManager nsd=(NsdManager)getSystemService(NSD_SERVICE);ArrayList<NsdServiceInfo> found=new ArrayList<>();ArrayAdapter<String> adapter=new ArrayAdapter<>(this,android.R.layout.simple_list_item_1);AlertDialog dialog=new AlertDialog.Builder(this).setTitle("Advertised IPP printers").setAdapter(adapter,(d,w)->{NsdServiceInfo s=found.get(w);host.setText(s.getHost().getHostAddress());port.setText(""+s.getPort());byte[] rp=s.getAttributes().get("rp");path.setText(rp==null?"/ipp/print":"/"+new String(rp,java.nio.charset.StandardCharsets.UTF_8).replaceFirst("^/+",""));protocol.setSelection(s.getServiceType().contains("_ipps")?1:0);byte[] pdl=s.getAttributes().get("pdl");String formats=pdl==null?"":new String(pdl,java.nio.charset.StandardCharsets.UTF_8).toLowerCase(java.util.Locale.ROOT);driver.setSelection(formats.contains("application/pdf")?0:formats.contains("application/postscript")?4:formats.contains("application/vnd.hp-pcl")?3:5);}).setNegativeButton("Close",null).create();dialog.setOnDismissListener(d->stopDiscovery());dialog.show();
        for(String type:new String[]{"_ipp._tcp.","_ipps._tcp."}){NsdManager.DiscoveryListener l=new NsdManager.DiscoveryListener(){public void onDiscoveryStarted(String t){}public void onDiscoveryStopped(String t){}public void onStartDiscoveryFailed(String t,int e){}public void onStopDiscoveryFailed(String t,int e){}public void onServiceLost(NsdServiceInfo s){}public void onServiceFound(NsdServiceInfo s){try{nsd.resolveService(s,new NsdManager.ResolveListener(){public void onResolveFailed(NsdServiceInfo s,int e){}public void onServiceResolved(NsdServiceInfo s){runOnUiThread(()->{found.add(s);adapter.add(s.getServiceName()+" — "+s.getHost().getHostAddress());});}});}catch(Exception ignored){}}};listeners.add(l);try{nsd.discoverServices(type,NsdManager.PROTOCOL_DNS_SD,l);}catch(Exception ignored){}}
    }
    void stopDiscovery(){NsdManager n=(NsdManager)getSystemService(NSD_SERVICE);for(NsdManager.DiscoveryListener l:listeners)try{n.stopServiceDiscovery(l);}catch(Exception ignored){}listeners.clear();}
    @Override protected void onDestroy(){stopDiscovery();executor.shutdownNow();super.onDestroy();}
}
