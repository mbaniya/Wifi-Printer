package org.wifiprinter.mobile;

import com.sun.net.httpserver.HttpServer;
import java.io.*;
import java.net.*;
import java.nio.charset.StandardCharsets;
import java.util.Arrays;
import java.util.concurrent.atomic.AtomicInteger;

/** In-process HTTP fixtures. No discovery, printer or LAN access. */
public final class FlatbedTest {
    public static void main(String[] args)throws Exception{
        HttpServer server=HttpServer.create(new InetSocketAddress("127.0.0.1",0),0);
        AtomicInteger jobs=new AtomicInteger(),pages=new AtomicInteger();
        byte[] marker={(byte)255,(byte)216,(byte)255,1};
        server.createContext("/eSCL/ScanJobs",exchange->{
            try{
                if(exchange.getRequestMethod().equals("POST")){
                    String request=new String(exchange.getRequestBody().readAllBytes(),StandardCharsets.UTF_8);
                    if(!request.contains("Platen")||!request.contains("image/jpeg")){exchange.sendResponseHeaders(400,-1);return;}
                    int i=jobs.incrementAndGet();
                    exchange.getResponseHeaders().set("Location",i==2?"/unrelated":"http://scanner.invalid/eSCL/ScanJobs/"+i);
                    exchange.sendResponseHeaders(i==3?302:201,-1);
                }else{
                    int n=pages.incrementAndGet();
                    if(n==1){exchange.sendResponseHeaders(503,-1);return;}
                    byte[] data=n==2?marker:new byte[]{1,2,3};
                    exchange.sendResponseHeaders(200,data.length);
                    exchange.getResponseBody().write(data);
                }
            }finally{exchange.close();}
        });
        server.start();
        try{
            URL url=URI.create("http://127.0.0.1:"+server.getAddress().getPort()+"/eSCL/ScanJobs").toURL();
            assert Arrays.equals(marker,Flatbed.scan(url));
            assert jobs.get()==1&&pages.get()==2;
            for(int i=2;i<=4;i++){
                try{Flatbed.scan(url);throw new AssertionError("Accepted invalid response "+i);}
                catch(IOException expected){}
            }
            assert jobs.get()==4&&pages.get()==3;
            System.out.println("PASS flatbed request, pending page, origin pinning, redirects, invalid path and non-JPEG response");
        }finally{server.stop(0);}
    }
}
