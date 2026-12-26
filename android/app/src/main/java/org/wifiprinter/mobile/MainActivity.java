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
    CheckBox publishPrinter;
    TextView editorTitle, serviceState, pageCount, pageRange, saveScan;
    byte[] pendingExport;
    Spinner paper,scale,sides,color;
    CheckBox rotate,economy;
    EditText nickname;
    LinearLayout documentPanel, pageButtons;
    ScrollView pageScroll;
    View resumePreview;
    Button printAction;
    String currentTab = "Home";

    void openDocument(String mime) {
        Intent request = new Intent(Intent.ACTION_OPEN_DOCUMENT);
        request.setType(mime);
        request.addCategory(Intent.CATEGORY_OPENABLE);
        startActivityForResult(request, 1);
    }

    private LinearLayout dashboard, nav, savedList, options;
    private TextView heading, gear, heroName, heroHint, heroSwitch, previewTarget;
    private boolean dark;
    private int ink, muted, surface, accent;
    private final int[] art={R.drawable.wp0,R.drawable.wp1,R.drawable.wp2,R.drawable.wp3,R.drawable.wp4};

    @Override protected void attachBaseContext(Context base) {
        SharedPreferences prefs=base.getSharedPreferences("appearance",0);
        android.content.res.Configuration config=new android.content.res.Configuration(base.getResources().getConfiguration());
        int night=prefs.getInt("theme",0);
        if(night!=0)config.uiMode=(config.uiMode & ~48)|(night==1?16:32);
        if(prefs.getInt("size",0)==1)config.fontScale=Math.max(1.18f,config.fontScale);
        super.attachBaseContext(base.createConfigurationContext(config));
    }
    int dp(int v){return Math.round(v*getResources().getDisplayMetrics().density);}
    android.graphics.drawable.GradientDrawable shape(int fill,int radius){
        android.graphics.drawable.GradientDrawable bg=new android.graphics.drawable.GradientDrawable();
        bg.setCornerRadius(dp(radius));bg.setColor(fill);return bg;
    }
    TextView type(String text,int size,boolean bold){
        TextView v=new TextView(this);v.setText(text);v.setTextSize(size);v.setTextColor(bold?ink:muted);
        if(bold)v.setTypeface(Typeface.DEFAULT_BOLD);return v;
    }
    LinearLayout.LayoutParams weight(){return new LinearLayout.LayoutParams(0,-2,1);}
    void block(LinearLayout parent,View child,int space){
        LinearLayout.LayoutParams lp=new LinearLayout.LayoutParams(-1,-2);lp.bottomMargin=dp(space);
        parent.addView(child,lp);
    }
    ImageView art(int n){
        ImageView v=new ImageView(this);v.setImageResource(art[n]);v.setScaleType(ImageView.ScaleType.FIT_CENTER);
        v.setImportantForAccessibility(View.IMPORTANT_FOR_ACCESSIBILITY_NO);return v;
    }
    TextView action(String text,Runnable tap){
        TextView v=type(text,16,true);v.setGravity(Gravity.CENTER);v.setMinHeight(dp(48));v.setPadding(dp(10),dp(6),dp(10),dp(6));
        v.setBackground(shape(surface,16));v.setFocusable(true);v.setOnClickListener(x->tap.run());return v;
    }
    void row(LinearLayout parent,String text,Runnable tap){
        TextView v=action(text,tap);v.setGravity(Gravity.CENTER_VERTICAL);v.setPadding(dp(16),dp(10),dp(16),dp(10));
        int glyph=text.startsWith("Theme")?android.R.drawable.ic_menu_today:
            text.startsWith("Accent")?android.R.drawable.ic_menu_gallery:
            text.startsWith("Text size")?android.R.drawable.ic_menu_edit:
            text.startsWith("Privacy")?android.R.drawable.ic_lock_idle_lock:
            text.startsWith("Help")?android.R.drawable.ic_menu_help:
            text.startsWith("More options")?android.R.drawable.ic_menu_preferences:
            text.startsWith("Developer")?android.R.drawable.ic_menu_manage:0;
        android.graphics.drawable.Drawable left=glyph==0?symbol("Printers",accent):getDrawable(glyph).mutate();
        left.setTint(accent);left.setBounds(0,0,dp(20),dp(20));
        android.graphics.drawable.Drawable right=symbol("Next",muted);right.setBounds(0,0,dp(17),dp(17));
        v.setCompoundDrawables(left,null,right,null);v.setCompoundDrawablePadding(dp(9));
        v.setTextSize(15);block(parent,v,3);
    }
    void section(LinearLayout parent,String text){
        TextView v=type(text,17,true);v.setPadding(dp(4),dp(12),0,dp(7));parent.addView(v);
    }
    void buildFrame(){
        dark=(getResources().getConfiguration().uiMode&48)==32;
        ink=dark?0xfff5f8ff:0xff101832;muted=dark?0xffc6d5eb:0xff394763;
        surface=dark?0xff1c2a40:Color.WHITE;
        int[] accents=dark?new int[]{0xff95bfff,0xff72e2ca,0xffffbe99,0xffc4adff}:new int[]{0xff0954cb,0xff006956,0xff964114,0xff6342ae};
        accent=accents[getSharedPreferences("appearance",0).getInt("accent",0)];
        root=column();root.setBackgroundColor(dark?0xff091220:0xfff6f8ff);
        root.setPadding(dp(15),dp(6),dp(15),dp(6));
        LinearLayout top=new LinearLayout(this);top.setGravity(Gravity.CENTER_VERTICAL);
        heading=type("WiFi Printer",24,true);heading.setMinHeight(dp(compact()?48:56));heading.setGravity(Gravity.CENTER_VERTICAL);
        top.addView(heading,weight());
        gear=action("⚙",()->tab("Settings"));gear.setTextSize(25);gear.setContentDescription("Settings");gear.setMinWidth(dp(48));gear.setBackground(null);
        top.addView(gear);block(root,top,8);
        nav=new LinearLayout(this);nav.setPadding(0,dp(6),0,dp(3));nav.setBackground(shape(surface,20));
        for(String t:new String[]{"Home","Printers","History"}){
            Button item=new Button(this);item.setAllCaps(false);item.setText(t);item.setTextSize(12);
            item.setPadding(0,dp(5),0,dp(5));item.setStateListAnimator(null);item.setMinHeight(dp(54));
            item.setOnClickListener(v->tab(t));navigation.put(t,item);nav.addView(item,weight());
        }
    }
    android.graphics.drawable.Drawable symbol(String name,int color){
        Bitmap bmp=Bitmap.createBitmap(dp(24),dp(24),Bitmap.Config.ARGB_8888);
        Canvas canvas=new Canvas(bmp);canvas.scale(bmp.getWidth()/24f,bmp.getHeight()/24f);
        Paint p=new Paint(Paint.ANTI_ALIAS_FLAG);p.setColor(color);p.setStrokeWidth(2);p.setStyle(Paint.Style.STROKE);p.setStrokeJoin(Paint.Join.ROUND);
        if(name.equals("Next")){
            canvas.drawLine(9,5,16,12,p);canvas.drawLine(16,12,9,19,p);
        }else if(name.equals("Home")){
            Path h=new Path();h.moveTo(3,10);h.lineTo(12,3);h.lineTo(21,10);h.lineTo(21,21);h.lineTo(15,21);h.lineTo(15,14);h.lineTo(9,14);h.lineTo(9,21);h.lineTo(3,21);h.close();canvas.drawPath(h,p);
        }else if(name.equals("Printers")){
            canvas.drawRect(6,3,18,8,p);canvas.drawRoundRect(2,8,22,17,2,2,p);canvas.drawRect(6,14,18,21,p);
        }else{canvas.drawCircle(12,12,9,p);canvas.drawLine(12,6,12,12,p);canvas.drawLine(12,12,17,15,p);}
        return new android.graphics.drawable.BitmapDrawable(getResources(),bmp);
    }
    LinearLayout banner(boolean main){
        LinearLayout hero=new LinearLayout(this){
            @Override protected void onDraw(Canvas c){
                super.onDraw(c);Paint paint=new Paint(Paint.ANTI_ALIAS_FLAG);paint.setColor(0x261b66fa);
                float w=getWidth(),h=getHeight();
                for(int n=0;n<3;n++){
                    Path ridge=new Path();ridge.moveTo(w*.12f,h);
                    ridge.lineTo(w*.56f,h*(.38f+n*.13f));ridge.lineTo(w*.64f,h*(.45f+n*.13f));
                    ridge.lineTo(w*.88f,h*(.16f+n*.13f));ridge.lineTo(w,h*(.26f+n*.13f));ridge.lineTo(w,h);ridge.close();c.drawPath(ridge,paint);
                }
            }
        };
        hero.setWillNotDraw(false);hero.setClipToOutline(true);hero.setBackground(shape(dark?0xff152d5a:0xffe1e9ff,20));
        hero.setGravity(Gravity.CENTER_VERTICAL);hero.setPadding(dp(14),dp(9),dp(6),dp(9));hero.setMinimumHeight(dp(compact()?128:168));
        LinearLayout info=column();TextView title=type("",20,true),state=type("",15,false);
        String printer=val(nickname).isEmpty()?"My printer":val(nickname);
        boolean empty=val(host).isEmpty();title.setText(empty?"No printer":printer);state.setText(empty?"Set up to print":"Selected");
        block(info,title,4);block(info,state,6);
        if(main){
            heroName=title;heroHint=state;heroSwitch=action("",()->tab("Printers"));heroSwitch.setTextColor(accent);heroSwitch.setMinHeight(dp(44));heroSwitch.setTextSize(15);
            info.addView(heroSwitch,new LinearLayout.LayoutParams(-2,-2));
        }
        hero.addView(info,weight());hero.addView(art(0),new LinearLayout.LayoutParams(0,dp(compact()?97:132),1));return hero;
    }
    boolean compact(){return getResources().getConfiguration().screenHeightDp<710 || getResources().getConfiguration().screenWidthDp<350;}
    void tile(LinearLayout line,int n,String title,String hint,int light,int night,Runnable tap){
        LinearLayout box=column();box.setBackground(shape(dark?night:light,18));box.setPadding(dp(10),dp(6),dp(6),dp(10));
        int height=Math.min(120,Math.max(55,(getResources().getConfiguration().screenHeightDp-(compact()?505:535))/2));
        box.addView(art(n),new LinearLayout.LayoutParams(-1,dp(height)));
        box.addView(type(title,compact()?16:18,true));box.addView(type(hint,compact()?13:15,false));box.setContentDescription(title+", "+hint);
        box.setFocusable(true);box.setOnClickListener(v->tap.run());
        LinearLayout.LayoutParams lp=weight();lp.height=-1;if(line.getChildCount()>0)lp.leftMargin=dp(11);line.addView(box,lp);
    }
    void buildDashboard(){
        dashboard=column();home.addView(dashboard,0);block(dashboard,banner(true),16);
        LinearLayout first=new LinearLayout(this),second=new LinearLayout(this);
        if(getResources().getConfiguration().fontScale>1.25f || getResources().getConfiguration().screenWidthDp<310){
            first.setOrientation(LinearLayout.VERTICAL);second.setOrientation(LinearLayout.VERTICAL);
        }
        tile(first,1,"Documents","Print a PDF",0xffd4eaff,0xff183958,()->openDocument("application/pdf"));
        tile(first,2,"Photos","Print images",0xffffe1ca,0xff51382e,()->openDocument("image/*"));
        tile(second,3,"Camera Scan","Use your phone",0xffd3f2e7,0xff124745,()->startActivity(new Intent(this,ScanActivity.class)));
        tile(second,4,"Printer Scan","Use a scanner",0xffe8dfff,0xff39315b,this::findScanners);
        for(LinearLayout line:new LinearLayout[]{first,second}){
            if(line.getOrientation()==LinearLayout.VERTICAL){
                for(int i=0;i<2;i++){LinearLayout.LayoutParams lp=new LinearLayout.LayoutParams(-1,-2);lp.bottomMargin=dp(8);line.getChildAt(i).setLayoutParams(lp);}
            }
            block(dashboard,line,11);
        }
    }
    void refreshCards(){
        if(heroName==null)return;
        boolean empty=val(host).isEmpty();
        String printer=empty?"No printer":val(nickname).isEmpty()?"My printer":val(nickname);
        heroName.setText(printer);heroHint.setText(empty?"Set up to print":"Selected");heroSwitch.setText(empty?"Add Printer":"⇄  Switch");
        printAction.setText(empty?"Choose printer":input==null?"Print test page":"Print");
        previewTarget.setText(empty?"Add Printer":printer);
        savedList.removeAllViews();block(savedList,banner(false),6);
        if(!empty){
            LinearLayout actions=new LinearLayout(this);
            TextView edit=action("Edit",this::openEditor);
            TextView test=action("Test print",this::testSheet);
            edit.setTextColor(accent);test.setTextColor(accent);
            edit.setCompoundDrawablesWithIntrinsicBounds(android.R.drawable.ic_menu_edit,0,0,0);
            edit.getCompoundDrawables()[0].setTint(accent);
            test.setCompoundDrawablesWithIntrinsicBounds(symbol("Printers",accent),null,null,null);
            actions.addView(edit,weight());actions.addView(test,weight());
            block(savedList,actions,8);
        }
        SharedPreferences prefs=getPreferences(0);
        List<String> ids=new ArrayList<>(prefs.getStringSet("ids",Collections.emptySet()));
        if(prefs.contains("host"))ids.add("");
        ids.remove(active);
        if(!ids.isEmpty())section(savedList,"Other printers");
        for(String id:ids){
            String title=prefs.getString(profileKey(id,"name"),"");
            row(savedList,title.isEmpty()?"Saved printer":title,()->{
                restore(id);prefs.edit().putString("active",id).apply();printerEditor.setVisibility(View.GONE);updatePreview();refreshCards();
            });
        }

    }
    void openEditor(){
        editorTitle.setText(val(host).isEmpty()?"Add printer":"Edit printer");
        printerEditor.setVisibility(View.VISIBLE);
        pageScroll.post(()->pageScroll.scrollTo(0,printerEditor.getTop()));
    }
    private void previewSample(){
        // Debug-only visual test input. This path never calls submit or saves a profile.
        PdfDocument sample=new PdfDocument();
        try(ByteArrayOutputStream bytes=new ByteArrayOutputStream()){
            for(int n=1;n<=3;n++){
                PdfDocument.Page page=sample.startPage(new PdfDocument.PageInfo.Builder(595,842,n).create());
                Canvas canvas=page.getCanvas();Paint brush=new Paint(Paint.ANTI_ALIAS_FLAG);
                brush.setColor(0xff152748);brush.setTextSize(34);brush.setTypeface(Typeface.DEFAULT_BOLD);
                canvas.drawText("Quarterly report",44,74,brush);
                brush.setTextSize(19);canvas.drawText("Sample "+n,44,114,brush);
                for(int k=0;k<5;k++){
                    brush.setColor(0xff347af0);canvas.drawRect(52+100*k,355-k*46,113+100*k,390,brush);
                    brush.setColor(0xffc8d2e9);canvas.drawRect(47,470+k*52,550,478+k*52,brush);
                }
                sample.finishPage(page);
            }
            sample.writeTo(bytes);input=bytes.toByteArray();
            source=File.createTempFile("preview",".pdf",getCacheDir());
            try(FileOutputStream out=new FileOutputStream(source)){out.write(input);}
            pages=3;pdf=true;name="Quarterly report";previewIndex=0;updatePreview();showDocument();
        }catch(IOException e){toast("Sample document unavailable");}finally{sample.close();}
    }


    void testSheet(){
        saveScan.setVisibility(View.GONE);
        if(source!=null)source.delete();
        source=null;input=null;name="Test page";pdf=false;pages=1;previewIndex=0;
        range.setText("");updatePreview();showDocument();
    }
    void appearance(String key,String title,String...items){
        SharedPreferences prefs=getSharedPreferences("appearance",0);
        row(preferences,title+"    ·    "+items[prefs.getInt(key,0)],()->new AlertDialog.Builder(this)
            .setTitle(title).setSingleChoiceItems(items,prefs.getInt(key,0),(d,i)->{
                prefs.edit().putInt(key,i).apply();d.dismiss();
                if(input!=null||printerEditor.getVisibility()==View.VISIBLE)toast("Saved. Applies on next launch.");
                else {getIntent().setAction(Intent.ACTION_MAIN);recreate();}
            }).show());
    }
    void buildSettings(){
        section(preferences,"Appearance");
        appearance("theme","Theme","System","Light","Dark");
        TextView swatchTitle=type("Accent colour",15,true);swatchTitle.setPadding(dp(12),dp(8),0,dp(4));preferences.addView(swatchTitle);
        appearance("size","Text size","System","Large");
        LinearLayout palette=new LinearLayout(this);palette.setGravity(Gravity.CENTER);
        for(int n=0;n<4;n++){
            int position=n;
            boolean selected=getSharedPreferences("appearance",0).getInt("accent",0)==n;
            TextView tone=action(selected?"✓":"",()->{
                getSharedPreferences("appearance",0).edit().putInt("accent",position).apply();
                if(input!=null||printerEditor.getVisibility()==View.VISIBLE)toast("Applies next launch.");
                else recreate();
            });
            tone.setContentDescription(new String[]{"Blue","Mint","Peach","Lavender"}[n]);
            tone.setSelected(selected);tone.setTextColor(0xff152747);
            tone.setBackground(shape(new int[]{0xff91baff,0xff89e7d5,0xffffc59b,0xffd0b6ff}[n],24));
            LinearLayout.LayoutParams params=new LinearLayout.LayoutParams(dp(48),dp(48));
            params.setMargins(dp(6),dp(4),dp(6),dp(4));palette.addView(tone,params);
        }
        preferences.addView(palette,preferences.indexOfChild(swatchTitle)+1);
        section(preferences,"Printing");
        row(preferences,"Default printer",()->tab("Printers"));
        row(preferences,"Android print service",()->{
            new AlertDialog.Builder(this).setTitle("Print from other apps")
            .setMessage("Edit a saved IPP printer, enable Show in Android Print and save. Then turn on WiFi Printer in Android printing settings. Open a PDF in another app and choose Print.")
            .setNegativeButton("Close",null).setPositiveButton("Open settings",(dialog,which)->{

            try{startActivity(new Intent(android.provider.Settings.ACTION_PRINT_SETTINGS));}
            catch(ActivityNotFoundException e){toast("Printing settings unavailable.");}
            }).show();
        });
        serviceState=(TextView)preferences.getChildAt(preferences.getChildCount()-1);

        section(preferences,"General");
        row(preferences,"Privacy & storage",()->new AlertDialog.Builder(this).setTitle("On this device").setMessage("Documents are prepared locally. Clear job records in History. Use encrypted IPPS when available.").setPositiveButton("OK",null).show());
        row(preferences,"Help & support",()->new AlertDialog.Builder(this).setTitle("Printer setup").setMessage("Connect to the same Wi-Fi. In Printers, find nearby printers or add your router queue manually.").setPositiveButton("OK",null).show());
        row(preferences,"Developer options",()->diagnostics.setVisibility(diagnostics.getVisibility()==View.VISIBLE?View.GONE:View.VISIBLE));
    }
    void findScanners(){
        stopDiscovery();
        NsdManager manager=(NsdManager)getSystemService(NSD_SERVICE);
        Map<String,NsdServiceInfo> matches=new TreeMap<>();
        AlertDialog dialog=new AlertDialog.Builder(this).setTitle("Printer Scan").setMessage("Searching for AirScan scanners…").setNegativeButton("Close",null).show();
        dialog.setOnDismissListener(d->stopDiscovery());
        Runnable finish=()->{
            if(!dialog.isShowing())return;
            stopDiscovery();
            if(matches.isEmpty()){dialog.setMessage("No AirScan scanners found. A USB router may share only printing.");return;}
            dialog.dismiss();
            String[] names=matches.keySet().toArray(new String[0]);
            new AlertDialog.Builder(this).setTitle("Select flatbed scanner").setItems(names,(d,index)->{
                boolean tls=names[index].endsWith(" · TLS");
                manager.resolveService(matches.get(names[index]),new NsdManager.ResolveListener(){
                    public void onResolveFailed(NsdServiceInfo i,int code){runOnUiThread(()->toast("Scanner unavailable."));}
                    public void onServiceResolved(NsdServiceInfo i){runOnUiThread(()->{
                        if(isDestroyed()||isFinishing())return;
                        new AlertDialog.Builder(MainActivity.this).setTitle("Scan one page?")
                            .setMessage("Place a page on the glass. Use trusted Wi-Fi. "+(tls?"":"This scan will travel unencrypted."))
                            .setNegativeButton("Cancel",null).setPositiveButton(tls?"Scan":"Allow once",(d2,z)->readScanner(i,tls)).show();
                    });}
                });
            }).setNegativeButton("Cancel",null).show();
        };
        for(String type:new String[]{"_uscan._tcp.","_uscans._tcp."}){
            NsdManager.DiscoveryListener listener=new NsdManager.DiscoveryListener(){
                public void onDiscoveryStarted(String s){}
                public void onDiscoveryStopped(String s){}
                public void onStartDiscoveryFailed(String s,int code){}
                public void onStopDiscoveryFailed(String s,int code){}
                public void onServiceFound(NsdServiceInfo info){runOnUiThread(()->matches.put(info.getServiceName()+(type.contains("uscans")?" · TLS":" · HTTP"),info));}
                public void onServiceLost(NsdServiceInfo info){runOnUiThread(()->matches.remove(info.getServiceName()+(type.contains("uscans")?" · TLS":" · HTTP")));}
            };
            try{manager.discoverServices(type,NsdManager.PROTOCOL_DNS_SD,listener);listeners.add(listener);}
            catch(RuntimeException ignored){}
        }
        pageScroll.postDelayed(finish,6500);
    }
    void readScanner(NsdServiceInfo info,boolean tls){
        if(busy)return;
        busy=true;
        AlertDialog progress=new AlertDialog.Builder(this).setTitle("Scanning…").setMessage("Receiving one page from the flatbed.").setCancelable(false).show();
        executor.execute(()->{
            File temp=null;
            try{
                byte[] jpeg=Flatbed.scan(Flatbed.endpoint(info.getHost().getHostAddress(),info.getPort(),info.getAttributes().get("rs"),tls));
                temp=File.createTempFile("flatbed",".jpg",getCacheDir());
                try(FileOutputStream out=new FileOutputStream(temp)){out.write(jpeg);}
                File result=temp;
                runOnUiThread(()->{
                    try{
                        busy=false;
                        if(isDestroyed())return;
                        progress.dismiss();
                        load(Uri.fromFile(result));
                        if(input!=null){name="Flatbed scan.jpg";filename.setText(name);saveScan.setVisibility(View.VISIBLE);}
                    }finally{result.delete();}
                });
            }catch(Exception error){
                if(temp!=null)temp.delete();
                runOnUiThread(()->{
                    busy=false;
                    if(!isDestroyed()){progress.dismiss();toast("No page received. Check the scanner and 300 dpi colour JPEG support.");}
                });
            }
        });
    }
    void showDocument() {
        resumePreview.setVisibility(View.GONE);
        documentPanel.setVisibility(View.VISIBLE);
        tab("Home");
    }

    @Override public void onBackPressed() {
        if ("Printers".equals(currentTab) && printerEditor.getVisibility()==View.VISIBLE) {
            show.setChecked(false);
            printerEditor.setVisibility(View.GONE);
        } else if (!"Home".equals(currentTab)) {
            tab("Home");
        } else if (documentPanel.getVisibility()==View.VISIBLE) {
            documentPanel.setVisibility(View.GONE);
            if(input!=null)resumePreview.setVisibility(View.VISIBLE);
            tab("Home");
        } else super.onBackPressed();
    }
    LinearLayout root, home, settings, jobs, preferences, printerEditor, diagnostics;
    final Map<String,Button> navigation=new LinkedHashMap<>(); TextView status,filename,history; ImageView preview;
    EditText host,port,path,user,password,copies,range; Spinner protocol,driver; CheckBox consent,remember,show,fit;
    byte[] input; String name="Test page"; boolean pdf; int pages=1, previewIndex=0; File source;
    final ExecutorService executor=Executors.newSingleThreadExecutor();
    boolean busy=false,loading=false; String credentialEndpoint="";
    static final PrintAttempt.Gate printGate=new PrintAttempt.Gate();
    PrintAttempt.Store printStore;
    SharedPreferences printSafetyPrefs;
    volatile String confirmedPrintTarget=""; // Local, noncredential destination details only.
    TextView printSafety;
    Button resolvePrint;
    final Handler safetyHandler=new Handler(Looper.getMainLooper());
    final Runnable refreshSafety=new Runnable(){public void run(){refreshPrintSafety();safetyHandler.postDelayed(this,1000);}};
    final List<NsdManager.DiscoveryListener> listeners=new ArrayList<>();
    @Override public void onCreate(Bundle b){super.onCreate(b);
        if(Build.VERSION.SDK_INT>=33){
            getOnBackInvokedDispatcher().registerOnBackInvokedCallback(android.window.OnBackInvokedDispatcher.PRIORITY_DEFAULT,()->{
                if(currentTab.equals("Home")&&documentPanel.getVisibility()!=View.VISIBLE)finish();
                else onBackPressed();
            });
        }
        if(b!=null&&b.containsKey("capture"))capture=new File(new File(getCacheDir(),"camera"),b.getString("capture"));
        SharedPreferences safety=getSharedPreferences("print-safety",MODE_PRIVATE);printSafetyPrefs=safety;
        printStore=new PrintAttempt.Store(){
            public boolean pending(){return safety.getBoolean("pending",false);}
            public boolean setPending(boolean value){
                SharedPreferences.Editor edit=safety.edit().putBoolean("pending",value);
                if(value)edit.putString("printer",confirmedPrintTarget);else edit.remove("printer");
                return edit.commit();
            }
        };
        buildFrame();
        home=column();settings=column();jobs=column();preferences=column();
        ScrollView scroll=new ScrollView(this);pageScroll=scroll;LinearLayout content=column();content.addView(home);content.addView(settings);content.addView(jobs);content.addView(preferences);scroll.addView(content);root.addView(scroll,new LinearLayout.LayoutParams(-1,0,1));root.addView(nav);setContentView(root);
        if(Build.VERSION.SDK_INT>=35)root.setOnApplyWindowInsetsListener((v,insets)->{
            Insets edges=insets.getInsets(WindowInsets.Type.systemBars()|WindowInsets.Type.displayCutout()|WindowInsets.Type.ime());
            v.setPadding(dp(15)+edges.left,dp(6)+edges.top,dp(15)+edges.right,dp(6)+edges.bottom);return insets;
        });
        status=label(preferences,"");
        printSafety=label(home,"");
        resolvePrint=new Button(this);resolvePrint.setText("I checked the printer / allow a new print");
        resolvePrint.setAllCaps(false);home.addView(resolvePrint);
        resolvePrint.setOnClickListener(v->new AlertDialog.Builder(this).setTitle("Unknown outcome")
            .setMessage("An earlier job may already have reached the printer. Verify the printer output and queue, and cancel any unwanted job before enabling another submission. This does not resend anything.")
            .setNegativeButton("Keep blocked",null).setPositiveButton("I checked",(d,w)->{
                if(printGate.acknowledgeUnknown(printStore))status.setText("New printing enabled. No job was resent.");
                refreshPrintSafety();
            }).show());
        section(jobs,"Printer activity");
        row(jobs,"Check printer queue",this::liveQueue);
        section(jobs,"Recent jobs");
        savedList=column();settings.addView(savedList);
        button(home,"Resume preview",()->{
            if(input!=null)showDocument();else toast("Choose a document or photo first.");
        });
        resumePreview=home.getChildAt(home.getChildCount()-1);
        resumePreview.setVisibility(View.GONE);
        documentPanel=column();home.addView(documentPanel);
        documentPanel.setVisibility(View.GONE);
        filename=label(documentPanel,name);filename.setGravity(Gravity.CENTER);filename.setTextColor(muted);
        preview=new ImageView(this);preview.setAdjustViewBounds(true);documentPanel.addView(preview,new LinearLayout.LayoutParams(-1,dp(210)));
        preview.setElevation(dp(4));filename.setTextSize(13);filename.setPadding(0,0,0,dp(3));
        preview.setScaleType(ImageView.ScaleType.FIT_CENTER);
        pageButtons=new LinearLayout(this);
        pageButtons.setGravity(Gravity.CENTER);pageButtons.setPadding(0,dp(4),0,0);
        block(documentPanel,pageButtons,6);
        TextView previous=action("‹",()->{if(previewIndex>0){previewIndex--;updatePreview();}});
        previous.setContentDescription("Previous page");
        TextView next=action("›",()->{if(previewIndex+1<pages){previewIndex++;updatePreview();}});
        next.setContentDescription("Next page");
        pageButtons.addView(previous,new LinearLayout.LayoutParams(dp(48),-2));
        pageCount=type("",15,true);pageCount.setPadding(dp(18),0,dp(18),0);
        pageButtons.addView(pageCount);
        pageButtons.addView(next,new LinearLayout.LayoutParams(dp(48),-2));
        previewTarget=action("Printer",()->tab("Printers"));
        previewTarget.setGravity(Gravity.CENTER_VERTICAL);
        previewTarget.setCompoundDrawablesWithIntrinsicBounds(symbol("Printers",accent),null,symbol("Next",muted),null);
        previewTarget.setCompoundDrawablePadding(dp(12));
        block(documentPanel,previewTarget,4);
        LinearLayout copyBar=new LinearLayout(this);copyBar.setGravity(Gravity.CENTER_VERTICAL);
        copyBar.addView(type("Copies",16,true),weight());
        copyBar.addView(action("−",()->adjustCopies(-1)),new LinearLayout.LayoutParams(dp(48),-2));
        copies=field(copyBar,"Copies","1");copies.setInputType(2);copies.setGravity(Gravity.CENTER);
        copies.setLayoutParams(new LinearLayout.LayoutParams(dp(56),-2));
        copyBar.addView(action("+",()->adjustCopies(1)),new LinearLayout.LayoutParams(dp(48),-2));
        copyBar.setBackground(shape(surface,14));copyBar.setPadding(dp(12),0,dp(4),0);
        block(documentPanel,copyBar,4);
        LinearLayout sizes=new LinearLayout(this);sizes.setGravity(Gravity.CENTER_VERTICAL);
        sizes.addView(type("Paper size",16,true),weight());
        paper=spinner(sizes,new String[]{"A4","US Letter","A5"});paper.setLayoutParams(weight());
        sizes.setMinimumHeight(dp(48));sizes.setPadding(dp(12),0,dp(4),0);sizes.setBackground(shape(surface,14));
        block(documentPanel,sizes,4);
        pageRange=action("Pages     All",()->{
            EditText entry=new EditText(this);entry.setHint("1,3-5 or blank for all");entry.setText(val(range));
            new AlertDialog.Builder(this).setTitle("Choose pages").setView(entry).setNegativeButton("Cancel",null)
                .setPositiveButton("Apply",(d,index)->{
                    try{
                        JobOptions.select(val(entry),pages);
                        range.setText(val(entry));updatePreview();
                    }catch(IOException error){toast("Check the page numbers.");}
                }).show();
        });
        pageRange.setGravity(Gravity.CENTER_VERTICAL);
        pageRange.setCompoundDrawablesWithIntrinsicBounds(null,null,symbol("Next",muted),null);
        block(documentPanel,pageRange,4);
        range=new EditText(this);
        options=column();
        saveScan=action("Save scan as JPEG",()->{
            pendingExport=input;
            try{startActivityForResult(new Intent(Intent.ACTION_CREATE_DOCUMENT).addCategory(Intent.CATEGORY_OPENABLE)
                .setType("image/jpeg").putExtra(Intent.EXTRA_TITLE,"Scan.jpg"),38);}
            catch(ActivityNotFoundException error){pendingExport=null;toast("Files unavailable.");}
        });
        saveScan.setVisibility(View.GONE);block(documentPanel,saveScan,4);
        row(options,"Print via Android",this::systemPrint);
        row(documentPanel,"More options",()->options.setVisibility(options.getVisibility()==View.VISIBLE?View.GONE:View.VISIBLE));
        documentPanel.addView(options);options.setVisibility(View.GONE);
        fit=new CheckBox(this);fit.setText("Enlarge PDF content");fit.setChecked(true);options.addView(fit);fit.setOnCheckedChangeListener((v,c)->updatePreview());
        String[] levels=new String[16];for(int i=0;i<levels.length;i++)levels[i]="Scale · "+(100-i*5)+"%";
        scale=spinner(options,levels);
        rotate=new CheckBox(this);rotate.setText("Rotate content 90°");options.addView(rotate);
        rotate.setOnCheckedChangeListener((v,c)->updatePreview());
        economy=new CheckBox(this);economy.setText("Save toner · Brother raster");options.addView(economy);
        sides=spinner(options,new String[]{"Printer default sides","One side","Duplex · long edge","Duplex · short edge"});
        color=spinner(options,new String[]{"Printer default colour","Colour","Monochrome"});
        for(Spinner layout:new Spinner[]{paper,scale})layout.setOnItemSelectedListener(new AdapterView.OnItemSelectedListener(){
            public void onNothingSelected(AdapterView<?> p){}
            public void onItemSelected(AdapterView<?> p,View v,int pos,long id){updatePreview();}
        });
        printAction=new Button(this);
        printAction.setText("Print");printAction.setAllCaps(false);printAction.setTextSize(18);
        printAction.setTextColor(0xffffffff);
        printAction.setBackgroundTintList(null);
        printAction.setMinHeight((int)(56*getResources().getDisplayMetrics().density));
        printAction.setOnClickListener(v->{
            if(val(host).isEmpty()){tab("Printers");return;}
            submit(true,false);
        });
        LinearLayout.LayoutParams printBar=new LinearLayout.LayoutParams(-1,-2);
        printBar.topMargin=dp(5);
        root.addView(printAction,root.indexOfChild(nav),printBar);
        printAction.setBackground(shape(0xff075bd7,28));
        TextView add=action("+  Add Printer",this::newPrinter);
        add.setBackground(shape(accent,24));add.setTextColor(dark?Color.BLACK:Color.WHITE);block(settings,add,9);
        block(settings,action("Find nearby printers",this::discover),10);
        printerEditor=column();settings.addView(printerEditor);printerEditor.setVisibility(View.GONE);
        editorTitle=type("Printer details",21,true);block(printerEditor,editorTitle,10);
        nickname=field(printerEditor,"Printer name","");
        host=field(printerEditor,"Printer address or router IP","");port=field(printerEditor,"Port","631");port.setInputType(2);
        path=field(printerEditor,"Queue path / LPD queue","/ipp/print");protocol=spinner(printerEditor,new String[]{"IPP","IPPS","RAW 9100","LPR / LPD","USB OTG","Bluetooth Classic SPP"});
        driver=spinner(printerEditor,new String[]{"Direct PDF","Brother raster (CUPS raw)","Brother raster (binary)","PCL 5 monochrome","PostScript","Choose driver","PWG Raster","Apple Raster (URF)"});driver.setSelection(5);
        section(printerEditor,"Access and permissions");
        user=field(printerEditor,"Printer username","");password=field(printerEditor,"Printer password","");password.setInputType(129);
        show=new CheckBox(this);show.setText("Show password");printerEditor.addView(show);show.setOnCheckedChangeListener((v,c)->password.setInputType(c?145:129));
        remember=new CheckBox(this);remember.setText("Remember password securely");printerEditor.addView(remember);
        consent=new CheckBox(this);consent.setText("Allow unencrypted connection on trusted Wi-Fi");printerEditor.addView(consent);
        publishPrinter=new CheckBox(this);
        publishPrinter.setText("Show in Android Print · saved HTTP approval also applies to future unencrypted background jobs");
        printerEditor.addView(publishPrinter);
        TextView saveButton=action("Save printer",this::save);
        saveButton.setBackground(shape(accent,24));saveButton.setTextColor(dark?Color.BLACK:Color.WHITE);
        block(printerEditor,saveButton,6);
        block(printerEditor,action("Close editor",()->{show.setChecked(false);printerEditor.setVisibility(View.GONE);pageScroll.scrollTo(0,0);}),6);

        section(settings,"Manage");
        row(settings,"Remove a saved printer",()->chooseProfile(true));
        section(settings,"Other connections");
        row(settings,"USB printer",()->pickDirect(true));
        row(settings,"Bluetooth printer",()->pickDirect(false));
        status.setVisibility(View.GONE);
        buildSettings();
        diagnostics=column();preferences.addView(diagnostics);diagnostics.setVisibility(View.GONE);
        preferences.removeView(status);diagnostics.addView(status);status.setVisibility(View.VISIBLE);
        button(diagnostics,"Check connection",()->submit(false,false));button(diagnostics,"Find shared CUPS queues",()->submit(false,true));
        button(diagnostics,"Validate IPP settings",()->submit(false,false,true));
        button(diagnostics,"Probe encrypted IPPS",this::probeIPPS);
        button(settings,"Live print queue",this::liveQueue);
        label(printerEditor,"Choose a print language supported by the printer. USB and Bluetooth require a compatible raw printer. IPP offers duplex and colour with Direct PDF.");
        history=type(getPreferences(0).getString("jobs","No jobs"),15,false);
        history.setBackground(shape(surface,16));history.setPadding(dp(16),dp(20),dp(16),dp(20));block(jobs,history,10);
        block(jobs,action("Clear history",()->new AlertDialog.Builder(this).setTitle("Clear print history?")
            .setMessage("This removes local records only. It won't cancel pending jobs.")
            .setNegativeButton("Cancel",null).setPositiveButton("Clear",(d,index)->{
                getPreferences(0).edit().remove("jobs").apply();history.setText("No jobs");
            }).show()),10);
        try{android.content.pm.PackageInfo info=getPackageManager().getPackageInfo(getPackageName(),0);label(jobs,"WiFi Printer "+info.versionName+" · build "+info.versionCode);}catch(android.content.pm.PackageManager.NameNotFoundException ignored){}
        restore();
        android.text.TextWatcher watcher=new android.text.TextWatcher(){public void beforeTextChanged(CharSequence s,int st,int c,int a){}public void onTextChanged(CharSequence s,int st,int before,int count){if(!loading&&!credentialEndpoint.equals(endpoint())){publishPrinter.setChecked(false);clearLogin();}}public void afterTextChanged(android.text.Editable e){}};
        for(EditText f:new EditText[]{host,port,path,user})f.addTextChangedListener(watcher);
        protocol.setOnItemSelectedListener(new AdapterView.OnItemSelectedListener(){
            public void onNothingSelected(AdapterView<?> p){}
            public void onItemSelected(AdapterView<?> p,View v,int pos,long id){
                if(!loading&&pos!=lastProtocol){
                    loading=true;
                    if(pos>=4||lastProtocol>=4)host.setText("");
                    publishPrinter.setChecked(false);lastProtocol=pos;
                    port.setText(pos==2?"9100":pos==3?"515":"631");
                    path.setText(pos==3?"lp":"/ipp/print");user.setText("");clearLogin();loading=false;
                }
                controls();
            }
        });
        driver.setOnItemSelectedListener(new AdapterView.OnItemSelectedListener(){
            public void onNothingSelected(AdapterView<?> p){}
            public void onItemSelected(AdapterView<?> p,View v,int pos,long id){controls();}
        });
        buildDashboard();tab("Home");updatePreview();handleShare(getIntent());
        if((getApplicationInfo().flags & android.content.pm.ApplicationInfo.FLAG_DEBUGGABLE)!=0){
            String screen=getIntent().getStringExtra("review");
            if(("Office".equals(screen)||"Printers".equals(screen)||"Preview".equals(screen))&&val(host).isEmpty()){
                // An unsaved, non-routable target for the debug emulator. Never send a job.
                host.setText("office.invalid");nickname.setText("Office Printer");refreshCards();
            }
            if("History".equals(screen)||"Settings".equals(screen)||"Printers".equals(screen))tab(screen);
            if("Crop".equals(screen))startActivity(new Intent(this,ScanActivity.class).putExtra("sampleCrop",true));
            if("Preview".equals(screen)&&input==null)previewSample();
            if("Setup".equals(screen)){tab("Printers");newPrinter();}
            if("Scanner".equals(screen))findScanners();
        }
    }
    void controls(){
        int m=protocol.getSelectedItemPosition(),d=driver.getSelectedItemPosition();
        for(View v:new View[]{user,password,remember,show})v.setVisibility(m<2?View.VISIBLE:View.GONE);
        publishPrinter.setVisibility(m<2?View.VISIBLE:View.GONE);
        consent.setVisibility(m!=1&&m<4?View.VISIBLE:View.GONE);
        port.setVisibility(m<4?View.VISIBLE:View.GONE);
        path.setVisibility(m<2||m==3?View.VISIBLE:View.GONE);
        host.setFocusableInTouchMode(m<4);host.setFocusable(m<4);
        economy.setVisibility(d==1||d==2?View.VISIBLE:View.GONE);
        sides.setVisibility(d==0&&m<2?View.VISIBLE:View.GONE);
        color.setVisibility(sides.getVisibility());
    }
    LinearLayout column(){LinearLayout l=new LinearLayout(this);l.setOrientation(LinearLayout.VERTICAL);return l;}
    TextView label(LinearLayout l,String s){TextView v=new TextView(this);v.setText(s);v.setPadding(0,10,0,10);l.addView(v);return v;}
    EditText field(LinearLayout l,String hint,String value){EditText v=new EditText(this);v.setSingleLine(true);v.setHint(hint);v.setText(value);
        if(l==printerEditor){
            v.setTextColor(ink);v.setHintTextColor(muted);v.setTextSize(16);v.setMinHeight(dp(48));
            v.setBackground(shape(surface,13));v.setPadding(dp(15),0,dp(15),0);
            v.setContentDescription(hint);block(l,v,6);
        }else l.addView(v);
        return v;}
    Spinner spinner(LinearLayout l,String[] options){Spinner s=new Spinner(this);s.setAdapter(new ArrayAdapter<String>(this,android.R.layout.simple_spinner_dropdown_item,options));if(l==printerEditor){
            s.setMinimumHeight(dp(48));
            android.graphics.drawable.Drawable arrow=symbol("Next",muted);
            android.graphics.drawable.LayerDrawable field=new android.graphics.drawable.LayerDrawable(
                new android.graphics.drawable.Drawable[]{shape(surface,13),arrow});
            field.setLayerGravity(1,Gravity.END|Gravity.CENTER_VERTICAL);
            field.setLayerSize(1,dp(18),dp(18));field.setLayerInsetRight(1,dp(12));
            s.setBackground(field);s.setPadding(dp(9),0,dp(34),0);block(l,s,6);
        }else l.addView(s);
        return s;}
    android.graphics.drawable.GradientDrawable card(int color){android.graphics.drawable.GradientDrawable d=new android.graphics.drawable.GradientDrawable();d.setColor(getColor(color));d.setCornerRadius(14*getResources().getDisplayMetrics().density);return d;}
    void tool(LinearLayout row,String title,int colour,Runnable action){
        Button b=new Button(this);b.setText(title);b.setAllCaps(false);b.setTextSize(14);b.setTextColor(getColor(R.color.pastel_text));b.setBackgroundTintList(android.content.res.ColorStateList.valueOf(getColor(colour)));
        b.setMinHeight((int)(76*getResources().getDisplayMetrics().density));LinearLayout.LayoutParams lp=new LinearLayout.LayoutParams(0,-2,1);lp.setMargins(4,4,4,4);row.addView(b,lp);b.setOnClickListener(v->action.run());
    }
    void button(LinearLayout l,String text,Runnable r){Button b=new Button(this);b.setText(text);b.setAllCaps(false);b.setTextSize(14);l.addView(b);b.setOnClickListener(v->r.run());}
    void tab(String t){
        currentTab=t;pageScroll.scrollTo(0,0);
        boolean main=t.equals("Home"),review=main&&documentPanel.getVisibility()==View.VISIBLE;
        heading.setText(review?"←  Print preview":main?"WiFi Printer":t.equals("Printers")?"My Printers":"←  "+t);
        heading.setOnClickListener(review||(!main&&!t.equals("Printers"))?v->onBackPressed():null);
        gear.setVisibility(t.equals("Settings")?View.GONE:View.VISIBLE);
        dashboard.setVisibility(review?View.GONE:View.VISIBLE);
        nav.setVisibility(review||t.equals("Settings")?View.GONE:View.VISIBLE);
        printAction.setVisibility(review?View.VISIBLE:View.GONE);
        for(Map.Entry<String,Button> e:navigation.entrySet()){
            Button item=e.getValue();boolean selected=e.getKey().equals(t);
            item.setBackground(shape(selected?(dark?0xff223e79:0xffd9e6ff):Color.TRANSPARENT,24));
            item.setTextColor(selected?accent:muted);item.setSelected(selected);
            item.setCompoundDrawablesWithIntrinsicBounds(null,symbol(e.getKey(),selected?accent:muted),null,null);
        }
        show.setChecked(false);home.setVisibility(main?View.VISIBLE:View.GONE);
        settings.setVisibility(t.equals("Printers")?View.VISIBLE:View.GONE);
        jobs.setVisibility(t.equals("History")?View.VISIBLE:View.GONE);
        preferences.setVisibility(t.equals("Settings")?View.VISIBLE:View.GONE);
        refreshCards();
    }
    String val(EditText t){return t.getText().toString().trim();}String endpoint(){return val(host)+"|"+val(port)+"|"+val(path)+"|"+protocol.getSelectedItemPosition()+"|"+val(user);}
    String active="";
    int lastProtocol=-1;
    String profileKey(String id,String key){return id.isEmpty()?key:"p."+id+"."+key;}
    void restore(){restore(getPreferences(0).getString("active",""));}
    void restore(String id){
        loading=true;
        active=id;
        SharedPreferences p=getPreferences(0);
        String k=profileKey(id,"");
        host.setText(p.getString(k+"host",""));port.setText(p.getString(k+"port","631"));
        path.setText(p.getString(k+"path","/ipp/print"));user.setText(p.getString(k+"user",""));
        nickname.setText(p.getString(k+"name",""));lastProtocol=p.getInt(k+"protocol",id.isEmpty()&&p.contains("host")?0:1);
        protocol.setSelection(lastProtocol);driver.setSelection(p.getInt(k+"driver",5));
        paper.setSelection(p.getInt(k+"paper",0));sides.setSelection(0);color.setSelection(0);
        credentialEndpoint=endpoint();
        String saved=Secrets.load(this,id,credentialEndpoint);
        password.setText(saved);remember.setChecked(!saved.isEmpty());
        publishPrinter.setChecked(p.getBoolean(k+"service",false));
        consent.setChecked(false);show.setChecked(false);loading=false;
        status.setText(val(host).isEmpty()?"Choose a document or configure a printer.":"Selected · "+val(nickname)+" "+val(host));
    }
    void chooseProfile(boolean delete){
        SharedPreferences p=getPreferences(0);
        List<String> ids=new ArrayList<>(p.getStringSet("ids",Collections.emptySet()));
        if(p.contains("host"))ids.add("");
        if(ids.isEmpty()){toast("Save a printer first.");return;}
        String[] names=new String[ids.size()];
        for(int i=0;i<names.length;i++){
            String k=profileKey(ids.get(i),"");names[i]=p.getString(k+"name","Printer")+" · "+p.getString(k+"host","");
        }
        new AlertDialog.Builder(this).setTitle(delete?"Remove a profile":"Select a printer").setItems(names,(dialog,i)->{
            String id=ids.get(i);
            if(!delete){restore(id);p.edit().putString("active",id).apply();updatePreview();return;}
            new AlertDialog.Builder(this).setTitle("Remove "+names[i]+" and its password?").setNegativeButton("Cancel",null)
            .setPositiveButton("Remove",(d,w)->{
                Secrets.clear(this,id);SharedPreferences.Editor edit=p.edit();
                for(String key:new String[]{"host","port","user","path","name","protocol","driver","paper","service","plainService"})edit.remove(profileKey(id,key));
                ids.remove(id);ids.remove("");edit.putStringSet("ids",new HashSet<>(ids));
                if(id.equals(p.getString("active","")))edit.remove("active");
                edit.apply();if(id.equals(active))restore();refreshCards();
            }).show();
        }).setNegativeButton("Cancel",null).show();
    }
    void newPrinter(){restore(UUID.randomUUID().toString());openEditor();status.setText("Configure a new printer");}
    void save(){
        try{
            if(val(host).isEmpty())throw new IOException("Enter a printer address.");
            if(protocol.getSelectedItemPosition()==4)throw new IOException("Select USB again after reconnecting. Device addresses can change.");
            int n=Integer.parseInt(val(port));if(n<1||n>65535)throw new IOException("Invalid port");
            SharedPreferences p=getPreferences(0);
            boolean publish=publishPrinter.isChecked()&&protocol.getSelectedItemPosition()<2;
            if(publish&&driver.getSelectedItemPosition()==5)throw new IOException("Choose a printer language first.");
            if(publish&&!val(user).isEmpty()&&(!remember.isChecked()||password.length()==0))throw new IOException("Remember credentials for background printing.");
            if(publish&&protocol.getSelectedItemPosition()==0&&!consent.isChecked())throw new IOException("Approve unencrypted IPP for background jobs or turn off Android Print.");
            String id=active.isEmpty()&&!p.contains("host")?UUID.randomUUID().toString():active;
            String k=profileKey(id,"");
            if(remember.isChecked()&&protocol.getSelectedItemPosition()<2&&!val(user).isEmpty())Secrets.save(this,id,endpoint(),password.getText().toString());
            else Secrets.clear(this,id);
            Set<String> ids=new HashSet<>(p.getStringSet("ids",Collections.emptySet()));if(!id.isEmpty())ids.add(id);
            p.edit().putStringSet("ids",ids).putString("active",id).putString(k+"name",val(nickname))
              .putString(k+"host",val(host)).putString(k+"port",val(port)).putString(k+"path",val(path))
              .putBoolean(k+"service",publish).putBoolean(k+"plainService",publish&&protocol.getSelectedItemPosition()==0&&consent.isChecked())
              .putString(k+"user",val(user)).putInt(k+"protocol",protocol.getSelectedItemPosition())
              .putInt(k+"driver",driver.getSelectedItemPosition()).putInt(k+"paper",paper.getSelectedItemPosition()).apply();
            active=id;status.setText("Saved · "+val(nickname)+" "+val(host));printerEditor.setVisibility(View.GONE);refreshCards();pageScroll.scrollTo(0,0);toast("Saved locally");
        }catch(Exception e){toast(e.getMessage());}
    }
    void clearLogin(){
        password.setText("");show.setChecked(false);remember.setChecked(false);
        consent.setChecked(false);credentialEndpoint=endpoint();
    }
    void pickDirect(boolean usb){
        try{DirectPrinter.pick(this,usb,(address,label)->{
            newPrinter();loading=true;lastProtocol=usb?4:5;protocol.setSelection(lastProtocol);
            host.setText(address);nickname.setText(label);loading=false;clearLogin();
            status.setText("Selected · "+label);
        });}catch(Exception e){toast(e.getMessage());}
    }
    @Override public void onRequestPermissionsResult(int code,String[] permissions,int[] results){
        super.onRequestPermissionsResult(code,permissions,results);
        if(code==12&&results.length>0&&results[0]==android.content.pm.PackageManager.PERMISSION_GRANTED)pickDirect(false);
    }
    File capture;
    void camera(){
        try{
            File folder=new File(getCacheDir(),"camera");folder.mkdirs();
            capture=File.createTempFile("scan",".jpg",folder);
            Uri uri=androidx.core.content.FileProvider.getUriForFile(this,getPackageName()+".capture",capture);
            Intent i=new Intent(android.provider.MediaStore.ACTION_IMAGE_CAPTURE);
            i.putExtra(android.provider.MediaStore.EXTRA_OUTPUT,uri);
            i.setClipData(ClipData.newRawUri("scan",uri));
            i.addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION|Intent.FLAG_GRANT_WRITE_URI_PERMISSION);
            startActivityForResult(i,2);
        }catch(Exception e){if(capture!=null)capture.delete();toast("Use the camera app and share the photo.");}
    }
    @Override protected void onSaveInstanceState(Bundle saved){
        if(capture!=null)saved.putString("capture",capture.getName());
        super.onSaveInstanceState(saved);
    }
    @Override protected void onResume(){super.onResume();
        if(Build.VERSION.SDK_INT>=33){
            PrintManager pm=getSystemService(PrintManager.class);
            if(pm!=null)serviceState.setText("Android print service   ·   "+(pm.isPrintServiceEnabled(new ComponentName(this,SavedPrinterService.class))?"On":"Off"));
        }
        safetyHandler.removeCallbacks(refreshSafety);safetyHandler.post(refreshSafety);
        if(history!=null){String saved=getPreferences(0).getString("jobs","No jobs");history.setText(saved);}}
    @Override protected void onPause(){safetyHandler.removeCallbacks(refreshSafety);show.setChecked(false);super.onPause();}
    void refreshPrintSafety(){
        if(printSafety==null||resolvePrint==null||printStore==null)return;
        PrintAttempt.State state=printGate.visible(printStore);
        printSafety.setVisibility(state==null?View.GONE:View.VISIBLE);
        resolvePrint.setVisibility(state==PrintAttempt.State.UNKNOWN?View.VISIBLE:View.GONE);
        if(state!=null){
            String printer=printSafetyPrefs.getString("printer","");
            printSafety.setText(PrintAttempt.describe(state)+(state==PrintAttempt.State.UNKNOWN&&!printer.isEmpty()?"\nEarlier job destination: "+printer:""));
        }
    }
    boolean canStartPrint(){
        if(printGate.available(printStore))return true;
        refreshPrintSafety();tab("Home");
        toast("A print is in progress or its outcome is unknown. Check the printer before printing again.");
        return false;
    }
    void toast(String s){Toast.makeText(this,s==null?"Error":s,Toast.LENGTH_LONG).show();}
    @Override protected void onActivityResult(int r,int c,Intent i){super.onActivityResult(r,c,i);if(r==1&&c==RESULT_OK&&i!=null)load(i.getData());
        if(r==38){
            byte[] jpeg=pendingExport;pendingExport=null;
            if(c==RESULT_OK&&jpeg!=null&&i!=null&&i.getData()!=null){
                Uri dest=i.getData();
                executor.execute(()->{
                    try(OutputStream out=getContentResolver().openOutputStream(dest,"wt")){
                        if(out==null)throw new IOException();
                        out.write(jpeg);
                    }catch(IOException|SecurityException error){runOnUiThread(()->toast("Could not save scan."));return;}
                    runOnUiThread(()->toast("Scan saved."));
                });
            }
        }
        if(r==2&&capture!=null){if(c==RESULT_OK)load(Uri.fromFile(capture));capture.delete();capture=null;}}
    void handleShare(Intent i){Uri u=null;
        if(Intent.ACTION_SEND.equals(i.getAction())){Object item=i.getParcelableExtra(Intent.EXTRA_STREAM);if(item instanceof Uri)u=(Uri)item;}
        if(Intent.ACTION_VIEW.equals(i.getAction()))u=i.getData();
        if(u!=null&&"content".equals(u.getScheme()))load(u);}
    void load(Uri u){saveScan.setVisibility(View.GONE);try(InputStream in=getContentResolver().openInputStream(u)){if(in==null)throw new IOException("Cannot open file");input=Transport.read(in,32*1024*1024);name="Document";if("content".equals(u.getScheme()))try(android.database.Cursor c=getContentResolver().query(u,null,null,null,null)){if(c!=null&&c.moveToFirst()){int n=c.getColumnIndex(android.provider.OpenableColumns.DISPLAY_NAME);if(n>=0)name=c.getString(n);}}pdf=input.length>=5&&new String(input,0,5,java.nio.charset.StandardCharsets.US_ASCII).equals("%PDF-");
        if(source!=null)source.delete();source=File.createTempFile("doc",".tmp",getCacheDir());try(FileOutputStream o=new FileOutputStream(source)){o.write(input);}
        pages=1;if(pdf){try(PdfRenderer r=new PdfRenderer(ParcelFileDescriptor.open(source,ParcelFileDescriptor.MODE_READ_ONLY))){pages=r.getPageCount();}}
        if(pages<1||pages>20)throw new IOException("Use 1–20 pages.");
        if(!pdf){BitmapFactory.Options opt=new BitmapFactory.Options();opt.inJustDecodeBounds=true;BitmapFactory.decodeByteArray(input,0,input.length,opt);if(opt.outWidth<1||opt.outHeight<1)throw new IOException("Unsupported image.");}
        previewIndex=0;range.setText("");updatePreview();showDocument();
    }catch(Exception e){if(source!=null)source.delete();input=null;pdf=false;pages=1;name="Test page";previewIndex=0;range.setText("");documentPanel.setVisibility(View.GONE);resumePreview.setVisibility(View.GONE);updatePreview();tab("Home");toast(e.getMessage());}}
    JobOptions options(){
        return new JobOptions(paper.getSelectedItemPosition(),100-scale.getSelectedItemPosition()*5,
            rotate.isChecked(),economy.isChecked(),sides.getSelectedItemPosition(),color.getSelectedItemPosition());
    }
    PrintEncoder encoder(){return new PrintEncoder(getCacheDir(),input,source,pdf);}
    void adjustCopies(int delta){
        int n=1;
        try{n=Integer.parseInt(val(copies));}catch(NumberFormatException ignored){}
        copies.setText(String.valueOf(Math.max(1,Math.min(10,n+delta))));
    }
    void updatePreview(){
        if(preview==null||fit==null||paper==null||color==null||scale==null||sides==null||rotate==null||economy==null||busy)return;
        filename.setText(name);filename.setSingleLine();filename.setEllipsize(android.text.TextUtils.TruncateAt.END);
        pageCount.setText((previewIndex+1)+" of "+pages);
        pageButtons.getChildAt(0).setEnabled(previewIndex>0);
        pageButtons.getChildAt(2).setEnabled(previewIndex+1<pages);
        pageRange.setText("Pages     "+(val(range).isEmpty()?"All":val(range)));
        ((View)copies.getParent()).setVisibility(input==null?View.GONE:View.VISIBLE);
        printAction.setText(val(host).isEmpty()?"Choose printer":input==null?"Print test page":"Print");
        LinearLayout.LayoutParams frame=(LinearLayout.LayoutParams)preview.getLayoutParams();
        int available=getResources().getConfiguration().screenHeightDp-(pages>1?535:445);
        frame.height=dp(Math.max(160,Math.min(280,available)));
        preview.setLayoutParams(frame);
        pageButtons.setVisibility(pages>1?View.VISIBLE:View.GONE);
        pageRange.setVisibility(pages>1?View.VISIBLE:View.GONE);
        fit.setVisibility(pdf?View.VISIBLE:View.GONE);
        JobOptions layout=options();
        try{preview.setImageBitmap(encoder().render(previewIndex,layout.width(),layout.height(),fit.isChecked(),layout));}
        catch(Exception e){preview.setImageDrawable(null);toast(e.getMessage());}
    }
    int[] selected()throws IOException{return JobOptions.select(val(range),pages);}
    void probeIPPS(){
        if(busy)return;
        try{
            final String h=val(host),q=val(path);final int p=Integer.parseInt(val(port));
            if(protocol.getSelectedItemPosition()!=0||h.isEmpty()||p<1||p>65535)throw new IOException("Select an IPP printer first.");
            final JobOptions opts=options();busy=true;enable(root,false);status.setText("Checking encrypted IPPS…");
            executor.execute(()->{
                try{
                    // Anonymous read-only request over system-verified TLS. Do not change settings.
                    Transport.ipp(h,p,q,true,"","","",null,11,false,opts);
                    runOnUiThread(()->{if(!isDestroyed())done("Encrypted queue responded. Select IPPS in printer setup if appropriate.",false,"",0);});
                }catch(Exception e){runOnUiThread(()->{if(!isDestroyed())done("Encrypted probe unsuccessful · "+e.getMessage(),false,"",0);});}
            });
        }catch(Exception e){toast(e.getMessage());}
    }
    void liveQueue(){
        if(busy)return;
        try{
            final String h=val(host),q=val(path),u=val(user),pw=password.getText().toString();
            final int p=Integer.parseInt(val(port)),mode=protocol.getSelectedItemPosition();
            final boolean allow=consent.isChecked(); final String target=endpoint(); final JobOptions opts=options();
            if(mode>1)throw new IOException("Live queues require IPP or IPPS.");
            if(h.isEmpty()||p<1||p>65535||!target.equals(credentialEndpoint))throw new IOException("Check printer address and login.");
            if(mode==0&&!allow)throw new IOException("Approve this unencrypted connection first.");
            busy=true;enable(root,false);status.setText("Reading print queue…");
            executor.execute(()->{
                try{
                    List<IppJobs.Entry> entries=IppJobs.parse(Transport.ipp(h,p,q,mode==1,u,pw,"",null,10,allow,opts));
                    runOnUiThread(()->{
                        if(isDestroyed())return;
                        done("Queue responded",false,"",0);
                        String[] labels=entries.stream().map(IppJobs.Entry::label).toArray(String[]::new);
                        AlertDialog.Builder dialog=new AlertDialog.Builder(this).setTitle("My active print jobs")
                            .setNegativeButton("Close",null).setNeutralButton("Refresh",(d,w)->liveQueue());
                        if(entries.isEmpty())dialog.setMessage("No active jobs returned. Some servers restrict queue access.");
                        else dialog.setItems(labels,(d,w)->{
                            IppJobs.Entry item=entries.get(w);
                            if(!item.cancellable()){toast("This job cannot be canceled.");return;}
                            new AlertDialog.Builder(this).setTitle("Cancel job #"+item.id+"?")
                                .setMessage("Pages already buffered by the printer may still print.")
                                .setNegativeButton("Keep job",null).setPositiveButton("Cancel job",(confirm,which)->{
                                    if(busy||printGate.visible(printStore)==PrintAttempt.State.PREPARING||printGate.visible(printStore)==PrintAttempt.State.SENDING||!target.equals(endpoint())||!target.equals(credentialEndpoint)
                                       ||!pw.equals(password.getText().toString())||allow!=consent.isChecked()){
                                        toast("Connection changed. Refresh the queue.");return;
                                    }
                                    busy=true;enable(root,false);status.setText("Requesting cancellation…");
                                    executor.execute(()->{
                                        try{Transport.ipp(h,p,q,mode==1,u,pw,"",null,8,allow,opts,item.id);
                                            runOnUiThread(()->{if(!isDestroyed()){done("Cancellation accepted. Check printer.",false,"",0);liveQueue();}});
                                        }catch(Exception e){runOnUiThread(()->{if(!isDestroyed())done(e instanceof Transport.UncertainOutcome?"Cancellation outcome unknown · Check the printer and refresh the queue before trying again.":"Cancellation rejected or not sent · "+e.getMessage(),false,"",0);});}
                                    });
                                }).show();
                        });
                        dialog.show();
                    });
                }catch(Exception e){runOnUiThread(()->{if(!isDestroyed())done("Queue unavailable · "+e.getMessage(),false,"",0);});}
            });
        }catch(Exception e){toast(e.getMessage());}
    }
    void submit(boolean print,boolean queues){ submit(print,queues,false); }
    void submit(boolean print,boolean queues,boolean validate){
        if(busy||print&&!canStartPrint())return;
        try{
            String h=val(host),q=val(path),u=val(user),pw=password.getText().toString();
            int p=Integer.parseInt(val(port)),mode=protocol.getSelectedItemPosition(),lang=driver.getSelectedItemPosition();
            boolean allow=consent.isChecked(),enlarge=fit.isChecked();JobOptions layout=options();
            if(p<1||p>65535||h.isEmpty())throw new IOException("Check printer address and port.");
            if(!endpoint().equals(credentialEndpoint))throw new IOException("Re-enter login details for this printer.");
            if(mode!=1&&mode<4&&!allow)throw new IOException("Allow unencrypted printing only on trusted Wi-Fi.");
            int[] selection=print&&input!=null?selected():new int[]{0};int count=PrintAttempt.copies(input==null,print&&input!=null?Integer.parseInt(val(copies)):1);
            int total=selection.length*count;
            if(count<1||count>10||total>100)throw new IOException("Choose 1–100 pages, up to 10 copies.");
            if((print||validate)&&lang==5)throw new IOException("Choose a compatible printer language or use system printing.");
            if(mode>=2&&!u.isEmpty())throw new IOException("This connection does not use HTTP authentication.");
            if((queues||validate)&&mode>=2)throw new IOException("Use an IPP or IPPS connection.");
            if(mode<2&&lang==0&&layout.sides>=2&&count>1&&selection.length%2==1)
                throw new IOException("Send odd-page duplex jobs one copy at a time.");
            final String target=endpoint(), title=name, printerLabel=val(nickname);
            final byte[] document=input;
            final File documentFile=source;
            Runnable action=()->{
                if(isDestroyed()||busy)return;
                if(print&&(!target.equals(endpoint())||document!=input||documentFile!=source||!pw.equals(password.getText().toString())||allow!=consent.isChecked())){
                    toast("Printer or document changed. Confirm again.");return;
                }
                if(print&&!printGate.begin(printStore)){canStartPrint();return;}
                if(print)confirmedPrintTarget=(printerLabel.isEmpty()?"":printerLabel+" · ")+h+(mode<4?":"+p:"")+(mode<2||mode==3?" · "+q:"");
                busy=true;enable(root,false);status.setText(print?PrintAttempt.describe(PrintAttempt.State.PREPARING):"Working…");refreshPrintSafety();
                executor.execute(()->{
                    PrintAttempt.State outcome=PrintAttempt.State.FAILED;
                    boolean directStarted=false, transferStarted=false, acknowledged=false;
                    String message="";
                    try{
                        byte[] data=print?encoder().encode(selection,count,lang,enlarge,layout):null;
                        String format=new String[]{"application/pdf","application/vnd.cups-raw","application/octet-stream",
                          "application/vnd.hp-PCL","application/postscript","","image/pwg-raster","image/urf"}[lang];
                        if(print){
                            if(data==null||data.length==0||format.isEmpty())throw new IOException("Printer-ready payload is empty or unsupported.");
                            printGate.sending(printStore); // Durable record precedes the first possible transfer.
                            transferStarted=true;
                            outcome=PrintAttempt.State.UNKNOWN; // Also remain conservative on fatal errors during transport.
                            runOnUiThread(()->{if(!isDestroyed()){status.setText(PrintAttempt.describe(PrintAttempt.State.SENDING));refreshPrintSafety();}});
                        }
                        if(mode<2){
                            byte[] r=Transport.ipp(h,p,queues?"/":q,mode==1,u,pw,format,data,queues?0x4002:print?2:validate?4:11,allow,layout);
                            if(print){acknowledged=true;outcome=PrintAttempt.fromIpp(Transport.jobState(r));}
                            if(queues){
                                String[] found=Transport.values(r,"printer-uri-supported").toArray(new String[0]);
                                runOnUiThread(()->new AlertDialog.Builder(this).setTitle(found.length==0?"No queues advertised":"Choose shared printer")
                                  .setItems(found,(d,w)->{loading=true;path.setText(found[w]);credentialEndpoint=endpoint();loading=false;})
                                  .setPositiveButton("Close",null).show());
                            }else if(!print&&!validate){
                                String formats=String.join(", ",Transport.values(r,"document-format-supported"));
                                String model=String.join(" ",Transport.values(r,"printer-make-and-model"));
                                String info=model+"\n"+formats+"\n"+String.join(", ",Transport.values(r,"sides-supported"))+"\n"+String.join(", ",Transport.values(r,"print-color-mode-supported"));
                                int suggested=JobOptions.suggest(formats,model);
                                runOnUiThread(()->{
                                    AlertDialog.Builder b=new AlertDialog.Builder(this).setTitle("Printer capabilities").setMessage(info).setNegativeButton("Close",null);
                                    if(suggested!=5)b.setPositiveButton("Use "+driver.getItemAtPosition(suggested),(d,w)->driver.setSelection(suggested));
                                    b.show();
                                });
                            }
                        }else if(mode<4){
                            Transport.socket(h,p,q,mode==3,data,allow);
                            if(print)outcome=mode==3?PrintAttempt.State.ACCEPTED:PrintAttempt.State.UNKNOWN;
                        }else{
                            directStarted=print;DirectPrinter.send(this,mode==4,h,data);
                            if(print)outcome=PrintAttempt.State.UNKNOWN; // USB/Bluetooth has no job acknowledgement.
                        }
                        message=print?PrintAttempt.describe(outcome):validate?"Settings accepted":"Connection responded";
                    }catch(Exception e){
                        if(print)outcome=(directStarted||acknowledged||e instanceof Transport.UncertainOutcome||transferStarted&&e instanceof RuntimeException)?PrintAttempt.State.UNKNOWN:PrintAttempt.State.FAILED;
                        message=print?PrintAttempt.describe(outcome)+(outcome==PrintAttempt.State.FAILED?" · "+e.getMessage():""):"Failed · "+e.getMessage();
                    }catch(OutOfMemoryError e){
                        if(print)outcome=transferStarted?PrintAttempt.State.UNKNOWN:PrintAttempt.State.FAILED;
                        message=print?PrintAttempt.describe(outcome):"Failed · Not enough memory.";
                    }finally{
                        if(print){
                            PrintAttempt.State stored=printGate.finish(printStore,outcome);
                            if(stored!=outcome||message.isEmpty())message=PrintAttempt.describe(stored);
                        }
                        final String result=message;
                        runOnUiThread(()->done(result,print,title,total,printerLabel));
                    }
                });
            };
            if(print&&mode==1&&document!=null&&pages==1&&total==1)action.run();
            else if(print)new AlertDialog.Builder(this).setTitle("Confirm printing").setMessage("Printer: "+(val(nickname).isEmpty()?h:val(nickname))+"\nDocument: "+name+"\nPaper: "+paper.getSelectedItem()+"\nCopies: "+count+"\nTotal pages: "+total+"\nDriver: "+driver.getSelectedItem()+(mode!=1&&mode<4?"\nUnencrypted connection — trusted Wi-Fi only.":""))
              .setNegativeButton("Cancel",null).setPositiveButton("Print "+total+(total==1?" page":" pages"),(d,w)->action.run()).show();
            else action.run();
        }catch(Exception e){toast(e.getMessage());}
    }
    void enable(View view,boolean value){view.setEnabled(value);if(view instanceof ViewGroup){ViewGroup g=(ViewGroup)view;for(int i=0;i<g.getChildCount();i++)enable(g.getChildAt(i),value);}}
    void done(String s,boolean record,String title,int count){done(s,record,title,count,val(nickname));}
    void done(String s,boolean record,String title,int count,String printerLabel){
        busy=false;if(!isDestroyed()){enable(root,true);status.setText(s);toast(s.startsWith("Failed")?"Check your connection and printer settings. Details are in Developer options.":s);refreshPrintSafety();}
        if(record){
            String old=getPreferences(0).getString("jobs","");
            // Store the outcome category, not an exception string that may contain credentials/addresses.
            String summary=s;
            if(s.startsWith(PrintAttempt.State.FAILED.label))summary=PrintAttempt.describe(PrintAttempt.State.FAILED);
            String now=java.text.DateFormat.getDateTimeInstance().format(new Date())+" · "+printerLabel+"\n"+title+" · "+count+(count==1?" page":" pages")+" · "+summary+"\n\n"+old;
            if(now.length()>10000)now=now.substring(0,10000);
            getPreferences(0).edit().putString("jobs",now).apply();if(!isDestroyed()){history.setText(now);}
        }
    }
    void systemPrint(){
        if(busy||!canStartPrint())return;
        if(input==null){toast("Use configured printing for the one-copy test page. Android system printing controls its own copies.");return;}
        try{
            int[] a=selected();boolean enlarge=fit.isChecked();JobOptions layout=options();
            PrintManager pm=(PrintManager)getSystemService(PRINT_SERVICE);
            pm.print(name,new PrintDocumentAdapter(){
                @Override public void onLayout(PrintAttributes old,PrintAttributes next,CancellationSignal cancel,LayoutResultCallback cb,Bundle extras){
                    if(cancel.isCanceled()){cb.onLayoutCancelled();return;}
                    cb.onLayoutFinished(new PrintDocumentInfo.Builder("WiFi Printer.pdf").setContentType(PrintDocumentInfo.CONTENT_TYPE_DOCUMENT).setPageCount(a.length).build(),true);
                }
                @Override public void onWrite(PageRange[] requested,ParcelFileDescriptor dest,CancellationSignal cancel,WriteResultCallback cb){
                    executor.execute(()->{
                        try(ParcelFileDescriptor.AutoCloseOutputStream o=new ParcelFileDescriptor.AutoCloseOutputStream(dest)){
                            if(cancel.isCanceled()){cb.onWriteCancelled();return;}
                            int[][] ranges=new int[requested.length][2];
                            for(int i=0;i<requested.length;i++)ranges[i]=new int[]{requested[i].getStart(),requested[i].getEnd()};
                            int[] subset=JobOptions.subset(a,ranges);
                            if(subset.length==0)throw new IOException("No pages selected.");
                            byte[] bytes=encoder().encode(subset,1,0,enlarge,layout);
                            if(cancel.isCanceled()){cb.onWriteCancelled();return;}
                            o.write(bytes);o.flush();cb.onWriteFinished(requested);
                        }catch(Exception e){cb.onWriteFailed(e.getMessage());}
                    });
                }
            },new PrintAttributes.Builder().setMediaSize(new PrintAttributes.MediaSize[]{PrintAttributes.MediaSize.ISO_A4,PrintAttributes.MediaSize.NA_LETTER,PrintAttributes.MediaSize.ISO_A5}[layout.paper]).build());
        }catch(Exception e){toast(e.getMessage());}
    }
    void discover(){
        stopDiscovery();NsdManager nsd=(NsdManager)getSystemService(NSD_SERVICE);
        ArrayList<NsdServiceInfo> found=new ArrayList<>();
        ArrayAdapter<String> adapter=new ArrayAdapter<>(this,android.R.layout.simple_list_item_1);
        AlertDialog dialog=new AlertDialog.Builder(this).setTitle("Nearby printers").setAdapter(adapter,(d,w)->{
            NsdServiceInfo s=found.get(w);newPrinter();loading=true;
            String type=s.getServiceType();
            lastProtocol=type.contains("_ipps")?1:type.contains("_printer.")?3:type.contains("pdl-datastream")?2:0;
            protocol.setSelection(lastProtocol);host.setText(s.getHost().getHostAddress());
            nickname.setText(s.getServiceName());port.setText(""+s.getPort());
            byte[] rp=s.getAttributes().get("rp");
            String queue=rp==null?(lastProtocol==3?"lp":"ipp/print"):new String(rp,java.nio.charset.StandardCharsets.UTF_8).replaceFirst("^/+","");
            path.setText(lastProtocol==3?queue:"/"+queue);
            byte[] pdl=s.getAttributes().get("pdl");
            int recommendation=JobOptions.suggest(pdl==null?"":new String(pdl,java.nio.charset.StandardCharsets.UTF_8),s.getServiceName());
            driver.setSelection(5);
            if(recommendation!=5)toast("Suggested language: "+driver.getItemAtPosition(recommendation)+". Confirm compatibility before selecting.");
            loading=false;clearLogin();status.setText("Selected · "+s.getServiceName());controls();
        }).setNegativeButton("Close",null).create();
        dialog.setOnDismissListener(d->stopDiscovery());dialog.show();
        Queue<NsdServiceInfo> list=new ArrayDeque<>();
        class Resolver implements NsdManager.ResolveListener {
            boolean resolving=false;
            void next(){
                if(resolving||list.isEmpty()||!dialog.isShowing())return;
                resolving=true;
                try{nsd.resolveService(list.remove(),this);}catch(Exception e){resolving=false;next();}
            }
            public void onResolveFailed(NsdServiceInfo s,int e){runOnUiThread(()->{resolving=false;next();});}
            public void onServiceResolved(NsdServiceInfo s){
                runOnUiThread(()->{
                    if(dialog.isShowing()&&s.getHost()!=null){
                        String label=s.getServiceName()+" · "+s.getHost().getHostAddress()+":"+s.getPort();
                        if(adapter.getPosition(label)<0){found.add(s);adapter.add(label);}
                    }
                    resolving=false;next();
                });
            }
        }
        Resolver resolver=new Resolver();
        for(String type:new String[]{"_ipp._tcp.","_ipps._tcp.","_printer._tcp.","_pdl-datastream._tcp."}){
            NsdManager.DiscoveryListener l=new NsdManager.DiscoveryListener(){
                public void onDiscoveryStarted(String t){}public void onDiscoveryStopped(String t){}
                public void onStartDiscoveryFailed(String t,int e){}public void onStopDiscoveryFailed(String t,int e){}
                public void onServiceLost(NsdServiceInfo s){}
                public void onServiceFound(NsdServiceInfo s){runOnUiThread(()->{list.add(s);resolver.next();});}
            };
            listeners.add(l);try{nsd.discoverServices(type,NsdManager.PROTOCOL_DNS_SD,l);}catch(Exception ignored){}
        }
    }
    void stopDiscovery(){NsdManager n=(NsdManager)getSystemService(NSD_SERVICE);for(NsdManager.DiscoveryListener l:listeners)try{n.stopServiceDiscovery(l);}catch(Exception ignored){}listeners.clear();}
    @Override protected void onDestroy(){safetyHandler.removeCallbacks(refreshSafety);stopDiscovery();File temp=source;if(temp!=null)executor.execute(()->temp.delete());executor.shutdown();super.onDestroy();}
}

