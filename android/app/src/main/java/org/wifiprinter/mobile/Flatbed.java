package org.wifiprinter.mobile;

import android.net.nsd.NsdServiceInfo;
import java.net.*;
import java.nio.charset.StandardCharsets;
import java.io.*;

final class Flatbed {
    private static final String REQUEST="<?xml version=\"1.0\" encoding=\"UTF-8\"?><scan:ScanSettings xmlns:scan=\"http://schemas.hp.com/imaging/escl/2011/05/03\" xmlns:pwg=\"http://www.pwg.org/schemas/2010/12/sm\"><pwg:Version>2.0</pwg:Version><scan:Intent>Document</scan:Intent><pwg:InputSource>Platen</pwg:InputSource><scan:InputSource>Platen</scan:InputSource><pwg:DocumentFormat>image/jpeg</pwg:DocumentFormat><scan:DocumentFormatExt>image/jpeg</scan:DocumentFormatExt><scan:ColorMode>RGB24</scan:ColorMode><scan:XResolution>300</scan:XResolution><scan:YResolution>300</scan:YResolution></scan:ScanSettings>";
    static URL endpoint(NsdServiceInfo info,boolean tls)throws Exception{
        byte[] txt=info.getAttributes().get("rs");
        String resource=txt==null?"eSCL":new String(txt,StandardCharsets.UTF_8).replaceAll("^/+|/+$","");
        if(!resource.matches("[a-zA-Z0-9_/-]+"))throw new IOException();
        String host=info.getHost().getHostAddress();
        Transport.local(host);
        return new URI(tls?"https":"http",null,host,info.getPort(),"/"+resource+"/ScanJobs",null,null).toURL();
    }
    private static HttpURLConnection connection(URL endpoint)throws IOException{
        HttpURLConnection c=(HttpURLConnection)endpoint.openConnection(Proxy.NO_PROXY);
        c.setConnectTimeout(5000);
        c.setReadTimeout(45000);
        c.setInstanceFollowRedirects(false);
        c.setUseCaches(false);
        return c;
    }
    static byte[] scan(URL endpoint)throws Exception{
        HttpURLConnection start=connection(endpoint);
        URL page;
        try{
            start.setRequestMethod("POST");
            start.setDoOutput(true);
            start.setRequestProperty("Content-Type","text/xml; charset=utf-8");
            byte[] request=REQUEST.getBytes(StandardCharsets.UTF_8);
            start.setFixedLengthStreamingMode(request.length);
            try(OutputStream out=start.getOutputStream()){out.write(request);}
            if(start.getResponseCode()!=201)throw new IOException();
            String path=new URL(endpoint,start.getHeaderField("Location")).getPath();
            String prefix=endpoint.getPath()+"/";
            if(!path.startsWith(prefix)||!path.substring(prefix.length()).matches("[a-zA-Z0-9_-]+"))throw new IOException();
            page=new URL(endpoint,path+"/NextDocument");
        }finally{start.disconnect();}
        for(int attempt=0;attempt<12;attempt++){
            HttpURLConnection result=connection(page);
            try{
                int status=result.getResponseCode();
                if(status==503){Thread.sleep(1000);continue;}
                if(status!=200)throw new IOException();
                try(InputStream in=result.getInputStream()){
                    byte[] bytes=Transport.read(in,32*1024*1024);
                    if(bytes.length<3||bytes[0]!=-1||bytes[1]!=(byte)0xd8||bytes[2]!=-1)throw new IOException();
                    return bytes;
                }
            }finally{result.disconnect();}
        }
        throw new IOException();
    }
}
