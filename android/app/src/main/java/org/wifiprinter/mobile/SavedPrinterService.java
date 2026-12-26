package org.wifiprinter.mobile;

import android.content.SharedPreferences;
import android.graphics.pdf.PdfRenderer;
import android.os.*;
import android.print.PrintAttributes;
import android.print.PrintJobInfo;
import android.print.PrinterCapabilitiesInfo;
import android.print.PrinterId;
import android.print.PrinterInfo;
import android.printservice.*;
import java.io.*;
import java.util.*;
import java.util.concurrent.*;
import java.util.concurrent.atomic.AtomicBoolean;

/** Android's spooler can only see explicitly enabled IPP profiles. */
public final class SavedPrinterService extends PrintService {
    private final ExecutorService worker=Executors.newSingleThreadExecutor();
    private final Handler main=new Handler(Looper.getMainLooper());
    private final Map<android.print.PrintJobId,AtomicBoolean> active=new HashMap<>();
    private SharedPreferences profiles(){return getSharedPreferences("MainActivity",MODE_PRIVATE);}
    private String prefix(String id){return id.equals("original")?"":"p."+id+".";}
    private boolean eligible(String id){
        SharedPreferences p=profiles();
        String k=prefix(id);
        int protocol=p.getInt(k+"protocol",-1), driver=p.getInt(k+"driver",5);
        return p.getBoolean(k+"service",false)&&!p.getString(k+"host","").isEmpty()
            && (protocol==1||protocol==0&&p.getBoolean(k+"plainService",false))
            && driver>=0&&driver<8&&driver!=5;
    }
    @Override protected PrinterDiscoverySession onCreatePrinterDiscoverySession(){
        return new PrinterDiscoverySession(){
            final SharedPreferences.OnSharedPreferenceChangeListener changes=(p,key)->{if(!isDestroyed())refresh();};
            void refresh(){
                SharedPreferences p=profiles();
                Set<String> ids=new HashSet<>(p.getStringSet("ids",Collections.emptySet()));
                ids.add("original");
                List<PrinterInfo> visible=new ArrayList<>();
                List<PrinterId> removed=new ArrayList<>();
                for(PrinterInfo printer:getPrinters()){
                    String key=printer.getId().getLocalId();
                    if(!ids.contains(key)||!eligible(key))removed.add(printer.getId());
                }
                if(!removed.isEmpty())removePrinters(removed);
                for(String id:ids){
                    if(!eligible(id))continue;
                    String k=prefix(id);
                    String name=p.getString(k+"name","");
                    PrinterId pid=generatePrinterId(id);
                    boolean direct=p.getInt(k+"driver",5)==0;
                    int mono=PrintAttributes.COLOR_MODE_MONOCHROME;
                    int paper=p.getInt(k+"paper",0);
                    PrinterCapabilitiesInfo caps=new PrinterCapabilitiesInfo.Builder(pid)
                        .addMediaSize(PrintAttributes.MediaSize.ISO_A4,paper==0)
                        .addMediaSize(PrintAttributes.MediaSize.NA_LETTER,paper==1)
                        .addMediaSize(PrintAttributes.MediaSize.ISO_A5,paper==2)
                        .addResolution(new PrintAttributes.Resolution("300","300 dpi",300,300),true)
                        .setMinMargins(PrintAttributes.Margins.NO_MARGINS)
                        .setColorModes(direct?mono|PrintAttributes.COLOR_MODE_COLOR:mono,mono).build();
                    visible.add(new PrinterInfo.Builder(pid,name.isEmpty()?"WiFi Printer":name,PrinterInfo.STATUS_IDLE)
                        .setDescription("Saved IPP queue · availability checked on send").setCapabilities(caps).build());
                }
                addPrinters(visible);
            }
            public void onStartPrinterDiscovery(List<PrinterId> priority){profiles().registerOnSharedPreferenceChangeListener(changes);refresh();}
            public void onStopPrinterDiscovery(){profiles().unregisterOnSharedPreferenceChangeListener(changes);}
            public void onValidatePrinters(List<PrinterId> ids){refresh();}
            public void onStartPrinterStateTracking(PrinterId id){refresh();}
            public void onStopPrinterStateTracking(PrinterId id){}
            public void onDestroy(){onStopPrinterDiscovery();}
        };
    }
    @Override protected void onRequestCancelPrintJob(PrintJob job){
        AtomicBoolean stop=active.get(job.getId());
        if(stop==null)job.cancel();else stop.set(true);
    }
    @Override protected void onPrintJobQueued(PrintJob job){
        PrintJobInfo info=job.getInfo();
        String id=info.getPrinterId().getLocalId();
        if(!eligible(id)){job.fail("Open WiFi Printer and enable this saved printer.");return;}
        if(!job.start())return;
        ParcelFileDescriptor pipe=job.getDocument().getData();
        if(pipe==null){job.fail("Cannot read document.");return;}
        AtomicBoolean stop=new AtomicBoolean();
        active.put(job.getId(),stop);
        worker.execute(()->{
            String error=null;
            boolean sent=false;
            try(InputStream stream=new ParcelFileDescriptor.AutoCloseInputStream(pipe)){
                sent=send(id,info,stream,stop);
            }catch(Exception | OutOfMemoryError ex){error="Check the saved printer and document in WiFi Printer.";}
            final String failure=error;
            final boolean delivered=sent;
            main.post(()->{
                active.remove(job.getId());
                if(delivered)job.complete();
                else if(getSharedPreferences("print-safety",0).getBoolean("pending",false))
                    job.fail("Delivery uncertain. Check the queue in WiFi Printer before retrying.");
                else if(stop.get())job.cancel();
                else job.fail(failure==null?"Printer busy or job rejected. Check WiFi Printer.":failure);
            });
        });
    }
    private boolean send(String id,PrintJobInfo info,InputStream stream,AtomicBoolean stop)throws Exception{
        SharedPreferences p=profiles(), safety=getSharedPreferences("print-safety",0);
        String k=prefix(id);
        Map<String,?> snapshot=p.getAll();
        String host=p.getString(k+"host",""),port=p.getString(k+"port","631"),path=p.getString(k+"path","/ipp/print"),user=p.getString(k+"user","");
        int protocol=p.getInt(k+"protocol",-1),driver=p.getInt(k+"driver",5);
        String endpoint=host+"|"+port+"|"+path+"|"+protocol+"|"+user;
        String password=Secrets.load(this,id.equals("original")?"":id,endpoint);
        if(!user.isEmpty()&&password.isEmpty())throw new IOException();
        PrintAttempt.Store store=new PrintAttempt.Store(){
            public boolean pending(){return safety.getBoolean("pending",false);}
            public boolean setPending(boolean value){
                return safety.edit().putBoolean("pending",value).putString("printer",value?host:"").commit();
            }
        };
        PrintAttempt.Gate gate=MainActivity.printGate;
        if(!gate.begin(store))return false;
        PrintAttempt.State state=PrintAttempt.State.FAILED;
        File file=null;
        try{
            int copies=info.getCopies();
            if(stop.get()||copies<1||copies>10)return false;
            file=File.createTempFile("spool",".pdf",getCacheDir());
            byte[] input=Transport.read(stream,32*1024*1024);
            try(FileOutputStream out=new FileOutputStream(file)){out.write(input);}
            int pages;
            try(PdfRenderer pdf=new PdfRenderer(ParcelFileDescriptor.open(file,ParcelFileDescriptor.MODE_READ_ONLY))){pages=pdf.getPageCount();}
            if(stop.get()||pages<1||pages>20||pages*copies>100)return false;
            PrintAttributes attributes=info.getAttributes();
            PrintAttributes.MediaSize size=attributes.getMediaSize().asPortrait();
            int paper=size.equals(PrintAttributes.MediaSize.NA_LETTER)?1:size.equals(PrintAttributes.MediaSize.ISO_A5)?2:0;
            JobOptions options=new JobOptions(paper,100,!attributes.getMediaSize().isPortrait(),false,0,
                driver==0?(attributes.getColorMode()==PrintAttributes.COLOR_MODE_COLOR?1:2):0);
            byte[] payload=new PrintEncoder(getCacheDir(),input,file,true).encode(JobOptions.select("",pages),copies,driver,false,options);
            String type=new String[]{"application/pdf","application/vnd.cups-raw","application/octet-stream","application/vnd.hp-PCL","application/postscript","","image/pwg-raster","image/urf"}[driver];
            if(!eligible(id)||!snapshot.equals(p.getAll())||stop.get())return false;
            gate.sending(store);
            state=PrintAttempt.State.UNKNOWN;
            if(stop.get()){state=PrintAttempt.State.CANCELLED;return false;}
            byte[] reply;
            try{reply=Transport.ipp(host,Integer.parseInt(port),path,protocol==1,user,password,type,payload,2,protocol==0,options);}
            catch(Transport.UncertainOutcome uncertain){throw uncertain;}
            catch(IOException rejected){state=PrintAttempt.State.FAILED;throw rejected;}
            state=PrintAttempt.fromIpp(Transport.jobState(reply));
            return state!=PrintAttempt.State.CANCELLED&&state!=PrintAttempt.State.FAILED;
        }finally{
            gate.finish(store,state);
            if(file!=null)file.delete();
        }
    }
    @Override public void onDestroy(){worker.shutdown();super.onDestroy();}
}
