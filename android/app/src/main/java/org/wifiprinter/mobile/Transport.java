package org.wifiprinter.mobile;
import java.io.*;
import java.net.*;
import java.nio.ByteBuffer;
import java.nio.charset.StandardCharsets;
import java.util.*;
import android.util.Base64;

final class Transport {
    /** The server may have acted. Never retry such an operation automatically. */
    static final class UncertainOutcome extends IOException {
        UncertainOutcome(String message, Throwable cause) { super(message, cause); }
    }
    private static final class ExplicitRejection extends IOException {
        ExplicitRejection(String message) { super(message); }
    }
    private static final int MAX_REPLY=2*1024*1024;
    private static boolean tokenChar(char c){
        return c>='a'&&c<='z'||c>='A'&&c<='Z'||c>='0'&&c<='9'||"!#$%&'*+.^_`|~-".indexOf(c)>=0;
    }
    private static int skipWhitespace(String s,int i){
        while(i<s.length()&&(s.charAt(i)==' '||s.charAt(i)=='\t'))i++;
        return i;
    }
    // Exact media type with case-insensitive type/subtype and syntactically valid parameters.
    private static boolean validMediaType(String type){
        if(type==null||type.length()>1024)return false;
        int i=skipWhitespace(type,0);
        if(!type.regionMatches(true,i,"application/ipp",0,15))return false;
        i=skipWhitespace(type,i+15);
        while(i<type.length()){
            if(type.charAt(i++)!=';')return false;
            i=skipWhitespace(type,i);
            int start=i;
            while(i<type.length()&&tokenChar(type.charAt(i)))i++;
            if(i==start)return false;
            i=skipWhitespace(type,i);
            if(i>=type.length()||type.charAt(i++)!='=')return false;
            i=skipWhitespace(type,i);
            if(i>=type.length())return false;
            if(type.charAt(i)=='"'){
                i++;boolean closed=false;
                while(i<type.length()){
                    char c=type.charAt(i++);
                    if(c=='"'){closed=true;break;}
                    if(c=='\\'){
                        if(i>=type.length())return false;
                        c=type.charAt(i++);
                    }
                    if(c!='\t'&&(c<0x20||c==0x7f||c>0xff))return false;
                }
                if(!closed)return false;
            }else{
                start=i;
                while(i<type.length()&&tokenChar(type.charAt(i)))i++;
                if(start==i)return false;
            }
            i=skipWhitespace(type,i);
        }
        return true;
    }
    private static boolean uncertainOperation(int op){return op==2||op==8;}
    private static UncertainOutcome uncertain(Throwable cause){
        // Do not expose a printer's untrusted response text, credentials or document contents.
        return new UncertainOutcome("Printer outcome unknown. Check the printer queue before retrying.",cause);
    }
    static void local(String host) throws Exception {
        for(InetAddress a:InetAddress.getAllByName(host)) {
            byte[] b=a.getAddress();
            boolean ula=b.length==16 && (b[0]&254)==252;
            if(!(a.isSiteLocalAddress()||a.isLinkLocalAddress()||ula)) throw new IOException("Use a local printer address.");
        }
    }
    static void attr(DataOutputStream d,int tag,String name,String value)throws IOException{
        byte[] n=name.getBytes(StandardCharsets.UTF_8),v=value.getBytes(StandardCharsets.UTF_8);
        if(n.length>255||v.length>32767)throw new IOException("IPP request attribute is too long.");
        d.writeByte(tag);d.writeShort(n.length);d.write(n);d.writeShort(v.length);d.write(v);
    }
    static byte[] ipp(String host,int port,String path,boolean tls,String user,String pass,String format,byte[] job,int op,boolean consent,JobOptions options)throws Exception{
        return ipp(host,port,path,tls,user,pass,format,job,op,consent,options,null);
    }
    static byte[] ipp(String host,int port,String path,boolean tls,String user,String pass,String format,byte[] job,int op,boolean consent,JobOptions options,Integer jobId)throws Exception{
        if(op==2&&(job==null||job.length==0))throw new IOException("No printer-ready data.");
        if(op!=2&&job!=null)throw new IOException("Unexpected print data for this operation.");
        if(!Arrays.asList(2,4,8,10,11,0x4002).contains(op))throw new IOException("Unsupported IPP operation.");
        local(host);if(!tls&&!consent)throw new IOException("Enable unencrypted printing only on trusted Wi-Fi.");
        if(!path.startsWith("/"))path="/"+path;
        URI url=new URI(tls?"https":"http",null,host,port,path,null,null);
        URI printer=new URI(tls?"ipps":"ipp",null,host,port,path,null,null);
        ByteArrayOutputStream buf=new ByteArrayOutputStream();DataOutputStream d=new DataOutputStream(buf);
        int id=new java.security.SecureRandom().nextInt(0x7ffffffe)+1;
        d.writeShort(0x0101);d.writeShort(op);d.writeInt(id);d.writeByte(1);
        attr(d,0x47,"attributes-charset","utf-8");attr(d,0x48,"attributes-natural-language","en");
        if(op!=0x4002)attr(d,0x45,"printer-uri",printer.toString());
        if(op==8){
            if(jobId==null||jobId<=0)throw new IOException("Invalid job ID.");
            d.writeByte(0x21);d.writeShort(6);d.write("job-id".getBytes(StandardCharsets.US_ASCII));d.writeShort(4);d.writeInt(jobId);
        }
        attr(d,0x42,"requesting-user-name",user.isEmpty()?"mobile":user);
        if(op==2||op==4){attr(d,0x42,"job-name","WiFi Printer");attr(d,0x49,"document-format",format);}
        else if(op==10){
            attr(d,0x44,"which-jobs","not-completed");
            d.writeByte(0x22);d.writeShort(7);d.write("my-jobs".getBytes(StandardCharsets.US_ASCII));d.writeShort(1);d.writeByte(1);
            attr(d,0x44,"requested-attributes","job-id");attr(d,0x44,"","job-name");attr(d,0x44,"","job-state");
        }else if(op!=8)attr(d,0x44,"requested-attributes","all");
        if(op==2||op==4){
            d.writeByte(2);
            // The app already expands requested copies into the payload; never inherit a printer's copy default.
            d.writeByte(0x21);d.writeShort(6);d.write("copies".getBytes(StandardCharsets.US_ASCII));
            d.writeShort(4);d.writeInt(1);
            if(format.equals("application/pdf")){
                attr(d,0x44,"media",options.media());
                if(options.sides!=0)attr(d,0x44,"sides",options.edges());
                if(options.color!=0)attr(d,0x44,"print-color-mode",options.colour());
            }
        }
        d.writeByte(3);
        HttpURLConnection c=(HttpURLConnection)url.toURL().openConnection(Proxy.NO_PROXY);
        c.setInstanceFollowRedirects(false);c.setConnectTimeout(10000);c.setReadTimeout(60000);
        c.setRequestMethod("POST");c.setDoOutput(true);c.setRequestProperty("Content-Type","application/ipp");
        if(!user.isEmpty())c.setRequestProperty("Authorization","Basic "+Base64.encodeToString((user+":"+pass).getBytes(StandardCharsets.UTF_8),Base64.NO_WRAP));
        boolean mayHaveSent=false;
        try{
            c.setFixedLengthStreamingMode((long)buf.size()+(job==null?0:job.length));
            // Streaming mode and disabled redirects prevent automatic POST replay on auth challenges or redirects.
            mayHaveSent=true;
            try(OutputStream o=c.getOutputStream()){buf.writeTo(o);if(job!=null)o.write(job);}
            int httpStatus=c.getResponseCode();
            if(httpStatus==401||httpStatus==403)throw new ExplicitRejection("HTTP "+httpStatus);
            if(httpStatus!=200)throw new IOException("HTTP "+httpStatus);
            if(!validMediaType(c.getContentType()))throw new IOException("Not an IPP response.");
            byte[] r;
            try(InputStream in=c.getInputStream()){r=read(in,MAX_REPLY);}
            Response response=Response.parse(r);
            if(response.id!=id)throw new IOException("Unexpected IPP response ID.");
            if(response.status>=0x0400&&response.status<=0x04ff)
                throw new ExplicitRejection(String.format(Locale.ROOT,"IPP 0x%04x",response.status));
            if(response.status>2)throw new IOException(String.format(Locale.ROOT,"IPP 0x%04x",response.status));
            response.validateOperation(op,jobId);
            return r;
        }catch(ExplicitRejection e){throw e;}
        catch(IOException|RuntimeException e){
            if(mayHaveSent&&uncertainOperation(op))throw uncertain(e);
            throw e;
        }finally{c.disconnect();}
    }

    /** Parsed top-level attributes. Collection members are validated but never mistaken for top-level job IDs. */
    static final class Response {
        final int id,status;
        final List<Group> groups=new ArrayList<>();
        Response(int id,int status){this.id=id;this.status=status;}

        static final class Attribute {
            final int tag;
            final String name;
            final byte[] value;
            Attribute(int tag,String name,byte[] value){this.tag=tag;this.name=name;this.value=value;}
            String text(){return new String(value,StandardCharsets.UTF_8);}
            int integer(){return ByteBuffer.wrap(value).getInt();}
        }
        static final class Group {
            final int tag;
            final List<Attribute> attrs=new ArrayList<>();
            Group(int tag){this.tag=tag;}
            Attribute unique(String key,int type,boolean required)throws IOException{
                Attribute found=null;
                for(Attribute attr:attrs)if(attr.name.equals(key)){
                    if(found!=null||attr.tag!=type)throw new IOException("Invalid or duplicate "+key+".");
                    found=attr;
                }
                if(required&&found==null)throw new IOException("Missing "+key+".");
                return found;
            }
        }
        private static final class Collection {
            boolean member,hasValue;
        }
        private static String name(byte[] bytes)throws IOException{
            if(bytes.length==0||bytes.length>255)throw new IOException("Invalid IPP attribute name length.");
            for(byte b:bytes)if(b<0x21||b>0x7e)throw new IOException("Invalid IPP attribute name.");
            return new String(bytes,StandardCharsets.US_ASCII);
        }
        private static byte[] field(DataInputStream d)throws IOException{
            int n=d.readUnsignedShort();
            // IPP length fields are signed shorts. Avoid allocating beyond available response data.
            if(n>32767||n>d.available())throw new IOException("Invalid IPP attribute length.");
            byte[] b=new byte[n];d.readFully(b);return b;
        }
        private static boolean supportedVersion(int major,int minor){
            return major==1&&(minor==0||minor==1)||major==2&&minor>=0&&minor<=2;
        }
        private static void validateValue(int tag,byte[] v)throws IOException{
            int n=v.length;
            boolean valid=true;
            switch(tag){
                case 0x10: case 0x11: case 0x12: case 0x13: case 0x15: case 0x16: case 0x17:
                case 0x34: case 0x37: valid=n==0;break;
                case 0x21: case 0x23: valid=n==4;break;
                case 0x22: valid=n==1&&(v[0]==0||v[0]==1);break;
                case 0x31: valid=n==11;break;
                case 0x32: valid=n==9&&(v[8]==3||v[8]==4);break;
                case 0x33: valid=n==8;break;
                case 0x35: case 0x36:
                    if(n<4){valid=false;break;}
                    int lang=(v[0]&255)*256+(v[1]&255);
                    if(lang==0||lang>63||2+lang+2>n){valid=false;break;}
                    int text=(v[2+lang]&255)*256+(v[3+lang]&255);
                    valid=4+lang+text==n;break;
                case 0x41: valid=n<=1023;break;
                case 0x42: valid=n<=255;break;
                case 0x44: valid=n>0&&n<=255;break;
                case 0x45: valid=n>0&&n<=1023;break;
                case 0x46: case 0x47: case 0x48: valid=n>0&&n<=63;break;
                case 0x49: valid=n>0&&n<=255;break;
                // Unknown extension tags retain length validation for legacy/vendor capabilities.
                default:break;
            }
            if(!valid)throw new IOException("Invalid IPP attribute value.");
        }
        static Response parse(byte[] data)throws IOException{
            if(data==null||data.length<9||data.length>MAX_REPLY)throw new IOException("Invalid IPP response size.");
            DataInputStream d=new DataInputStream(new ByteArrayInputStream(data));
            int major=d.readUnsignedByte(),minor=d.readUnsignedByte();
            if(!supportedVersion(major,minor))throw new IOException("Unsupported IPP response version.");
            int status=d.readUnsignedShort(),id=d.readInt();
            if(id<=0)throw new IOException("Invalid IPP response ID.");
            Response response=new Response(id,status);
            Group group=null;String previous=null;
            Deque<Collection> collections=new ArrayDeque<>();
            boolean end=false;
            int attrCount=0;
            while(d.available()>0){
                int tag=d.readUnsignedByte();
                if(tag<0x10){
                    if(!collections.isEmpty())throw new IOException("Unterminated IPP collection.");
                    if(tag==3){end=true;break;}
                    if(group==null&&tag!=1||group!=null&&tag==1||tag==0||tag>0x0a)
                        throw new IOException("Invalid IPP attribute group.");
                    if(response.groups.size()>=4096)throw new IOException("Too many IPP groups.");
                    group=new Group(tag);response.groups.add(group);previous=null;
                    continue;
                }
                if(group==null||++attrCount>65536)throw new IOException("Invalid IPP attribute count or group.");
                if(tag==0x7f){
                    tag=d.readInt(); // extended value-tag
                    if(tag<0x100)throw new IOException("Invalid extended IPP value tag.");
                }
                byte[] key=field(d),v=field(d);
                validateValue(tag,v);
                if(!collections.isEmpty()){
                    if(key.length!=0)throw new IOException("Unexpected named IPP collection member.");
                    Collection frame=collections.peek();
                    if(tag==0x4a){
                        if(frame.member&&!frame.hasValue)throw new IOException("Missing IPP collection member value.");
                        name(v);frame.member=true;frame.hasValue=false;
                    }else if(tag==0x37){
                        if(frame.member&&!frame.hasValue)throw new IOException("Missing IPP collection member value.");
                        collections.pop();
                    }else{
                        if(!frame.member)throw new IOException("Missing IPP collection member name.");
                        frame.hasValue=true;
                        if(tag==0x34){
                            if(collections.size()>=32)throw new IOException("IPP collection nesting too deep.");
                            collections.push(new Collection());
                        }
                    }
                    continue;
                }
                if(tag==0x37||tag==0x4a)throw new IOException("Unexpected IPP collection marker.");
                if(key.length>0)previous=name(key);
                if(previous==null)throw new IOException("Missing IPP attribute name.");
                group.attrs.add(new Attribute(tag,previous,v));
                if(tag==0x34)collections.push(new Collection());
            }
            if(!end||d.available()!=0)throw new IOException("Incomplete or trailing IPP response data.");
            if(response.groups.isEmpty())throw new IOException("Missing IPP operation attributes.");
            Group operation=response.groups.get(0);
            if(operation.attrs.size()<2||!operation.attrs.get(0).name.equals("attributes-charset")
                    ||!operation.attrs.get(1).name.equals("attributes-natural-language"))
                throw new IOException("Missing required IPP operation attributes.");
            String charset=operation.unique("attributes-charset",0x47,true).text();
            if(!charset.equalsIgnoreCase("utf-8")&&!charset.equalsIgnoreCase("us-ascii"))
                throw new IOException("Unsupported IPP response charset.");
            String language=operation.unique("attributes-natural-language",0x48,true).text();
            if(!language.matches("[A-Za-z0-9]+(?:-[A-Za-z0-9]+)*"))throw new IOException("Invalid IPP natural language.");
            return response;
        }
        List<Group> jobGroups(){
            List<Group> jobs=new ArrayList<>();
            for(Group g:groups)if(g.tag==2)jobs.add(g);
            return jobs;
        }
        private static void verifyJob(Group g,boolean requireUri,Integer expectedId)throws IOException{
            int id=g.unique("job-id",0x21,true).integer();
            if(id<=0||expectedId!=null&&id!=expectedId)throw new IOException("Invalid or unexpected IPP job ID.");
            Attribute uri=g.unique("job-uri",0x45,requireUri);
            if(uri!=null){
                try{
                    URI u=new URI(uri.text());
                    if(!u.isAbsolute()||u.getRawAuthority()==null
                            ||!("ipp".equalsIgnoreCase(u.getScheme())||"ipps".equalsIgnoreCase(u.getScheme())))
                        throw new IOException("Invalid IPP job URI.");
                }catch(URISyntaxException e){throw new IOException("Invalid IPP job URI.",e);}
            }
            Attribute state=g.unique("job-state",0x23,false);
            if(state!=null&&(state.integer()<3||state.integer()>9))throw new IOException("Invalid IPP job state.");
        }
        void validateOperation(int op,Integer expectedId)throws IOException{
            List<Group> jobs=jobGroups();
            for(Group g:groups){
                if(g.tag!=1&&g.tag!=5&&g.tag!=(op==11||op==0x4002?4:2))
                    throw new IOException("Unexpected IPP response group for this operation.");
            }
            if(op==2){
                // A legacy acknowledgement may omit state/reasons, but must identify the newly accepted job.
                // Missing state is not proof of completion. Do not require optional metadata to preserve tested legacy use.
                if(jobs.size()!=1)throw new IOException("Print acknowledgement must identify one job.");
                verifyJob(jobs.get(0),true,null);
            }else if(op==8||op==4){
                // A successful Cancel-Job or Validate-Job normally has only operation attributes.
                // Some print servers echo the job group; validate it rather than mistaking it for a new job.
                if(jobs.size()>1)throw new IOException("Ambiguous IPP job acknowledgement.");
                if(!jobs.isEmpty())verifyJob(jobs.get(0),false,op==8?expectedId:null);
            }else if(op==10){
                Set<Integer> ids=new HashSet<>();
                for(Group g:jobs){
                    verifyJob(g,false,null);
                    if(!ids.add(g.unique("job-id",0x21,true).integer()))throw new IOException("Ambiguous job IDs.");
                }
            }else if(op==11){
                if(groups.stream().noneMatch(g->g.tag==4&&!g.attrs.isEmpty()))
                    throw new IOException("Missing IPP printer attributes.");
            }
        }
    }
    static int jobState(byte[] r)throws IOException{
        Response response=Response.parse(r);
        for(Response.Group g:response.jobGroups()){
            Response.Attribute state=g.unique("job-state",0x23,false);
            if(state!=null)return state.integer();
        }
        return -1;
    }
    static List<String> values(byte[] r,String key)throws Exception{
        Set<String> result=new LinkedHashSet<>();
        for(Response.Group g:Response.parse(r).groups)for(Response.Attribute a:g.attrs)if(a.name.equals(key)&&a.tag>=0x41&&a.tag<=0x49){
            String p=a.text();
            if(key.equals("printer-uri-supported"))p=new URI(p).getPath();
            if(p!=null&&!p.isEmpty())result.add(p);
        }
        return new ArrayList<>(result);
    }
    static void socket(String host,int port,String queue,boolean lpr,byte[] job,boolean consent)throws Exception{
        if(!consent)throw new IOException("Enable unencrypted printing first.");local(host);
        boolean mayHaveSent=false;
        try(Socket s=new Socket()){s.connect(new InetSocketAddress(host,port),8000);s.setSoTimeout(15000);
            if(job==null)return;OutputStream o=s.getOutputStream();InputStream i=s.getInputStream();
            if(!lpr){mayHaveSent=true;o.write(job);o.flush();s.shutdownOutput();return;}
            String q=queue.replaceFirst("^/+","");if(!q.matches("[!-~]{1,127}"))throw new IOException("Invalid LPD queue.");
            command(o,i,2,q);String id=String.format(java.util.Locale.US,"%03d",new java.security.SecureRandom().nextInt(1000))+"mobile",df="dfA"+id,cf="cfA"+id;
            byte[] control=("Hmobile\nPmobile\nJWiFiPrinter\nl"+df+"\nU"+df+"\nNdocument\n").getBytes(StandardCharsets.US_ASCII);
            command(o,i,3,job.length+" "+df);mayHaveSent=true;o.write(job);o.write(0);o.flush();ack(i);
            command(o,i,2,control.length+" "+cf);o.write(control);o.write(0);o.flush();ack(i);
        }catch(IOException e){if(mayHaveSent)throw uncertain(e);throw e;}
    }
    static void command(OutputStream o,InputStream i,int c,String value)throws IOException{o.write(c);o.write((value+"\n").getBytes(StandardCharsets.US_ASCII));o.flush();ack(i);}
    static void ack(InputStream i)throws IOException{if(i.read()!=0)throw new IOException("LPD rejected command.");}
    static byte[] read(InputStream i,int max)throws IOException{ByteArrayOutputStream o=new ByteArrayOutputStream();byte[] b=new byte[8192];int n;while((n=i.read(b))!=-1){if(o.size()+n>max)throw new IOException("File too large.");o.write(b,0,n);}return o.toByteArray();}
}
