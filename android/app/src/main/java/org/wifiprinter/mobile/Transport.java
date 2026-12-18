package org.wifiprinter.mobile;
import java.io.*;
import java.net.*;
import java.nio.charset.StandardCharsets;
import android.util.Base64;

final class Transport {
    static void local(String host) throws Exception {
        for(InetAddress a:InetAddress.getAllByName(host)) {
            byte[] b=a.getAddress();
            boolean ula=b.length==16 && (b[0]&254)==252;
            if(!(a.isSiteLocalAddress()||a.isLinkLocalAddress()||ula)) throw new IOException("Use a local printer address.");
        }
    }
    static void attr(DataOutputStream d,int tag,String name,String value)throws IOException{
        byte[] n=name.getBytes(StandardCharsets.UTF_8),v=value.getBytes(StandardCharsets.UTF_8);
        d.writeByte(tag);d.writeShort(n.length);d.write(n);d.writeShort(v.length);d.write(v);
    }
    static byte[] ipp(String host,int port,String path,boolean tls,String user,String pass,String format,byte[] job,int op,boolean consent,JobOptions options)throws Exception{
        return ipp(host,port,path,tls,user,pass,format,job,op,consent,options,null);
    }
    static byte[] ipp(String host,int port,String path,boolean tls,String user,String pass,String format,byte[] job,int op,boolean consent,JobOptions options,Integer jobId)throws Exception{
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
        if((op==2||op==4)&&format.equals("application/pdf")){
            d.writeByte(2);
            attr(d,0x44,"media",options.media());
            if(options.sides!=0)attr(d,0x44,"sides",options.edges());
            if(options.color!=0)attr(d,0x44,"print-color-mode",options.colour());
        }
        d.writeByte(3);
        HttpURLConnection c=(HttpURLConnection)url.toURL().openConnection(Proxy.NO_PROXY);
        c.setInstanceFollowRedirects(false);c.setConnectTimeout(10000);c.setReadTimeout(60000);
        c.setRequestMethod("POST");c.setDoOutput(true);c.setRequestProperty("Content-Type","application/ipp");
        if(!user.isEmpty())c.setRequestProperty("Authorization","Basic "+Base64.encodeToString((user+":"+pass).getBytes(StandardCharsets.UTF_8),Base64.NO_WRAP));
        try{
            c.setFixedLengthStreamingMode(buf.size()+(job==null?0:job.length));try(OutputStream o=c.getOutputStream()){buf.writeTo(o);if(job!=null)o.write(job);}
            if(c.getResponseCode()!=200)throw new IOException("HTTP "+c.getResponseCode());
            if(c.getContentType()==null||!c.getContentType().startsWith("application/ipp"))throw new IOException("Not an IPP response.");
            byte[] r;try(InputStream in=c.getInputStream()){r=read(in,2*1024*1024);}
            if(r.length<9||java.nio.ByteBuffer.wrap(r,4,4).getInt()!=id)throw new IOException("Invalid IPP response.");
            int status=((r[2]&255)<<8)|(r[3]&255);if(status>=0x100)throw new IOException(String.format("IPP 0x%04x",status));
            return r;
        }finally{c.disconnect();}
    }
    static java.util.List<String> values(byte[] r,String key)throws Exception{
        java.util.List<String> result=new java.util.ArrayList<>();
        DataInputStream d=new DataInputStream(new ByteArrayInputStream(r,8,r.length-8));String name="";
        while(d.available()>0){int tag=d.readUnsignedByte();if(tag==3)break;if(tag<16){name="";continue;}
            int n=d.readUnsignedShort();byte[] nb=new byte[n];d.readFully(nb);if(n>0)name=new String(nb,StandardCharsets.UTF_8);
            int v=d.readUnsignedShort();byte[] vb=new byte[v];d.readFully(vb);
            if(name.equals(key)){
                String p=new String(vb,StandardCharsets.UTF_8);
                if(key.equals("printer-uri-supported")) p=new URI(p).getPath();
                if(p!=null&&!p.isEmpty()&&!result.contains(p))result.add(p);
            }
        }return result;
    }
    static void socket(String host,int port,String queue,boolean lpr,byte[] job,boolean consent)throws Exception{
        if(!consent)throw new IOException("Enable unencrypted printing first.");local(host);
        try(Socket s=new Socket()){s.connect(new InetSocketAddress(host,port),8000);s.setSoTimeout(15000);
            if(job==null)return;OutputStream o=s.getOutputStream();InputStream i=s.getInputStream();
            if(!lpr){o.write(job);o.flush();s.shutdownOutput();return;}
            String q=queue.replaceFirst("^/+","");if(!q.matches("[!-~]{1,127}"))throw new IOException("Invalid LPD queue.");
            command(o,i,2,q);String id=String.format(java.util.Locale.US,"%03d",new java.security.SecureRandom().nextInt(1000))+"mobile",df="dfA"+id,cf="cfA"+id;
            byte[] control=("Hmobile\nPmobile\nJWiFiPrinter\nl"+df+"\nU"+df+"\nNdocument\n").getBytes(StandardCharsets.US_ASCII);
            command(o,i,3,job.length+" "+df);o.write(job);o.write(0);o.flush();ack(i);
            command(o,i,2,control.length+" "+cf);o.write(control);o.write(0);o.flush();ack(i);
        }
    }
    static void command(OutputStream o,InputStream i,int c,String value)throws IOException{o.write(c);o.write((value+"\n").getBytes(StandardCharsets.US_ASCII));o.flush();ack(i);}
    static void ack(InputStream i)throws IOException{if(i.read()!=0)throw new IOException("LPD rejected command.");}
    static byte[] read(InputStream i,int max)throws IOException{ByteArrayOutputStream o=new ByteArrayOutputStream();byte[] b=new byte[8192];int n;while((n=i.read(b))!=-1){if(o.size()+n>max)throw new IOException("File too large.");o.write(b,0,n);}return o.toByteArray();}
}
