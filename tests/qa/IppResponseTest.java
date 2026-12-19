package org.wifiprinter.mobile;

import java.io.*;
import java.net.*;
import java.nio.charset.StandardCharsets;
import java.util.*;

/** Synthetic response and delivery tests. No actual printer or network traffic. */
public final class IppResponseTest {
    static int op,opens,submissions;
    static String mode;
    static int passed;
    static final JobOptions OPTIONS=new JobOptions(0,100,false,false,0,0);

    static void attr(DataOutputStream d,int tag,String name,byte[] bytes)throws IOException{
        byte[] key=name.getBytes(StandardCharsets.US_ASCII);
        d.writeByte(tag);d.writeShort(key.length);d.write(key);d.writeShort(bytes.length);d.write(bytes);
    }
    static void str(DataOutputStream d,int tag,String name,String value)throws IOException{
        attr(d,tag,name,value.getBytes(StandardCharsets.UTF_8));
    }
    static void num(DataOutputStream d,int tag,String key,int value)throws IOException{
        ByteArrayOutputStream bytes=new ByteArrayOutputStream();new DataOutputStream(bytes).writeInt(value);
        attr(d,tag,key,bytes.toByteArray());
    }
    static void job(DataOutputStream d,int id,boolean uri,boolean duplicate)throws IOException{
        d.writeByte(2);
        num(d,0x21,"job-id",id);
        if(duplicate)num(d,0x21,"job-id",id);
        if(uri)str(d,0x45,"job-uri","ipp://192.168.1.1/jobs/"+id);
        num(d,0x23,"job-state",5);
    }
    static void collection(DataOutputStream d,boolean closed)throws IOException{
        attr(d,0x34,"opaque-col",new byte[0]);
        str(d,0x4a,"","job-id");
        num(d,0x21,"",999);
        if(closed)attr(d,0x37,"",new byte[0]);
    }
    static byte[] reply(byte[] request)throws IOException{
        ByteArrayOutputStream bytes=new ByteArrayOutputStream();
        DataOutputStream d=new DataOutputStream(bytes);
        int version=mode.equals("futureMinor")?0x0102:mode.equals("v2")?0x0202:mode.equals("legacy")?0x0100:0x0101;
        d.writeShort(version);
        d.writeShort(mode.equals("clientReject")?0x0400:mode.equals("serverReject")?0x0500:mode.equals("reservedSuccess")?0x00ff:0);
        d.write(request,4,4);
        d.writeByte(1);
        if(!mode.equals("missingOperationAttribute"))str(d,0x47,"attributes-charset","utf-8");
        str(d,0x48,"attributes-natural-language","en");
        if(mode.equals("duplicateCharset"))str(d,0x47,"attributes-charset","utf-8");
        if(mode.equals("badNameLength")){d.writeByte(0x41);d.writeShort(32767);}
        if(mode.equals("badValueLength")){d.writeByte(0x41);d.writeShort(1);d.writeByte('x');d.writeShort(32767);}
        if(mode.equals("missingName")){d.writeByte(5);str(d,0x41,"","orphan");}
        if(mode.equals("badBoolean"))attr(d,0x22,"flag",new byte[]{2});
        if(mode.equals("shortInteger"))attr(d,0x21,"number",new byte[]{1,2,3});
        if(mode.equals("badTextWithLanguage"))attr(d,0x35,"status-message",new byte[]{0,1,'e',0,8,'x'});
        if(mode.equals("unknownGroup"))d.writeByte(0x0e);
        if(mode.equals("repeatedOperation"))d.writeByte(1);
        if(mode.equals("unterminatedCollection"))collection(d,false);
        if(mode.equals("orphanCollectionMember"))str(d,0x4a,"","member");
        if(op==2||op==10){
            if(!mode.equals("missingIdentity")){
                if(mode.equals("idWrongTag")){
                    d.writeByte(2);str(d,0x42,"job-id","42");str(d,0x45,"job-uri","ipp://192.168.1.1/jobs/42");
                }else if(mode.equals("wrongUri")){
                    d.writeByte(2);num(d,0x21,"job-id",42);str(d,0x45,"job-uri","not-a-uri");
                }else{
                    job(d,mode.equals("zeroJobId")?0:42,!mode.equals("missingUri"),mode.equals("duplicateId"));
                }
                if(mode.equals("collectionIsolated"))collection(d,true);
                if(mode.equals("multipleJobs"))job(d,42,true,false);
            }
        }
        if(op==8&&mode.equals("wrongCancelTarget"))job(d,43,true,false);
        if(op==11&&!mode.equals("missingPrinterAttributes")){
            d.writeByte(4);str(d,0x42,"printer-make-and-model","Synthetic printer");
            collection(d,true);
            str(d,0x49,"document-format-supported","application/pdf");
            str(d,0x49,"","image/pwg-raster");
        }
        d.writeByte(3);
        if(mode.equals("trailing"))d.writeByte(0);
        return bytes.toByteArray();
    }
    static final class Mock extends HttpURLConnection{
        final ByteArrayOutputStream body=new ByteArrayOutputStream();
        Mock(URL url){super(url);opens++;}
        @Override public boolean usingProxy(){return false;}
        @Override public void disconnect(){}
        @Override public void connect(){}
        @Override public OutputStream getOutputStream(){return body;}
        @Override public int getResponseCode()throws IOException{
            if(getInstanceFollowRedirects())throw new AssertionError("unsafe redirects");
            if(body.size()<9||body.toByteArray()[3]!=(byte)op)throw new AssertionError("unexpected request");
            if(op==2){submissions++;if(body.toByteArray()[body.size()-1]!=0x7a)throw new AssertionError("missing synthetic print data");}
            if(op==2||op==4){
                byte[] expectedCopies={0x21,0,6,'c','o','p','i','e','s',0,4,0,0,0,1};
                int matches=0;
                byte[] request=body.toByteArray();
                for(int i=0;i+expectedCopies.length<=request.length;i++)
                    if(Arrays.equals(Arrays.copyOfRange(request,i,i+expectedCopies.length),expectedCopies))matches++;
                if(matches!=1)throw new AssertionError("request must specify copies=1 once");
            }
            if(mode.equals("timeoutAfterSubmission"))throw new SocketTimeoutException("delivered without response");
            if(mode.equals("httpDenied"))return 401;
            if(mode.equals("httpServerError"))return 500;
            return 200;
        }
        @Override public String getContentType(){
            if(mode.equals("parameters"))return " Application/IPP ; charset=utf-8; x=\"a;b\" ";
            if(mode.equals("badParameter"))return "application/ipp; charset=";
            if(mode.equals("commaType"))return "application/ipp, text/plain";
            if(mode.equals("headerInjection"))return "application/ipp\r\nX: x";
            if(mode.equals("noType"))return null;
            return "application/ipp";
        }
        @Override public InputStream getInputStream() throws IOException{
            if(mode.equals("oversized"))return new ByteArrayInputStream(new byte[2*1024*1024+1]);
            return new ByteArrayInputStream(reply(body.toByteArray()));
        }
    }
    static byte[] transport(int operation,String testMode,boolean consent)throws Exception{
        mode=testMode;op=operation;opens=0;submissions=0;
        return Transport.ipp("192.168.1.1",631,"print",false,"","","application/pdf",
                op==2?new byte[]{0x11,0x7a}:null,op,consent,OPTIONS,op==8?42:null);
    }
    enum Outcome{ACCEPTED,FAILED,UNKNOWN}
    static byte[] check(int operation,String testMode,Outcome expected)throws Exception{
        Outcome actual;
        byte[] bytes=null;
        try{
            bytes=transport(operation,testMode,!testMode.equals("consent"));
            if(operation==10)IppJobs.parse(bytes);
            actual=Outcome.ACCEPTED;
        }catch(Transport.UncertainOutcome e){actual=Outcome.UNKNOWN;}
        catch(IOException e){actual=Outcome.FAILED;}
        if(actual!=expected||opens!=(testMode.equals("consent")?0:1)||submissions!=(operation==2&&!testMode.equals("consent")?1:0))
            throw new AssertionError("op="+operation+" "+testMode+" expected="+expected+" actual="+actual+" opens="+opens+" submissions="+submissions);
        System.out.println("PASS extended op="+operation+" "+testMode+" outcome="+actual+" submissions="+submissions);
        passed++;
        return bytes;
    }
    public static void main(String[] args)throws Exception{
        URL.setURLStreamHandlerFactory(protocol->new URLStreamHandler(){
            protected URLConnection openConnection(URL u){throw new AssertionError("unexpected proxy path");}
            protected URLConnection openConnection(URL u,Proxy p){return new Mock(u);}
        });
        for(int operation:new int[]{2,4,8}){
            Outcome malformed=operation==4?Outcome.FAILED:Outcome.UNKNOWN;
            for(String valid:new String[]{"valid","parameters","legacy","v2"})
                check(operation,valid,Outcome.ACCEPTED);
            for(String invalid:new String[]{"futureMinor","missingOperationAttribute","duplicateCharset","badNameLength",
                    "badValueLength","missingName","badBoolean","shortInteger","badTextWithLanguage","unknownGroup",
                    "repeatedOperation","unterminatedCollection","orphanCollectionMember","reservedSuccess","trailing",
                    "badParameter","commaType","headerInjection","noType","oversized","timeoutAfterSubmission","serverReject",
                    "httpServerError"})
                check(operation,invalid,malformed);
            for(String rejected:new String[]{"clientReject","httpDenied","consent"})
                check(operation,rejected,Outcome.FAILED);
        }
        for(String invalid:new String[]{"missingIdentity","missingUri","zeroJobId","idWrongTag","wrongUri","duplicateId","multipleJobs"})
            check(2,invalid,Outcome.UNKNOWN);
        check(8,"wrongCancelTarget",Outcome.UNKNOWN);
        byte[] printed=check(2,"collectionIsolated",Outcome.ACCEPTED);
        if(Transport.jobState(printed)!=5)throw new AssertionError("wrong printer job state");
        byte[] queue=check(10,"collectionIsolated",Outcome.ACCEPTED);
        List<IppJobs.Entry> entries=IppJobs.parse(queue);
        if(entries.size()!=1||entries.get(0).id!=42||entries.get(0).state!=5)
            throw new AssertionError("collection member corrupted queue identity");
        check(10,"multipleJobs",Outcome.FAILED);
        check(10,"duplicateId",Outcome.FAILED);
        check(10,"idWrongTag",Outcome.FAILED);
        check(10,"unterminatedCollection",Outcome.FAILED);
        // A legitimate empty queue is valid.
        if(!IppJobs.parse(check(10,"missingIdentity",Outcome.ACCEPTED)).isEmpty())throw new AssertionError("queue not empty");
        byte[] printer=check(11,"valid",Outcome.ACCEPTED);
        if(!Transport.values(printer,"document-format-supported").equals(Arrays.asList("application/pdf","image/pwg-raster")))
            throw new AssertionError("capability values did not preserve ordering");
        check(11,"missingPrinterAttributes",Outcome.FAILED);
        System.out.println("PASS "+passed+" extended cases; queue collection isolation, state and capability ordering verified");
    }
}
