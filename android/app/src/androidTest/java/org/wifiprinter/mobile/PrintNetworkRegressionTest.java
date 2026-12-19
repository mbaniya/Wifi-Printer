package org.wifiprinter.mobile;

import androidx.test.ext.junit.runners.AndroidJUnit4;
import org.junit.Test;
import org.junit.runner.RunWith;
import static org.junit.Assert.*;
import java.io.*;
import java.net.*;
import java.nio.charset.StandardCharsets;
import java.util.*;
import java.util.concurrent.*;

@RunWith(AndroidJUnit4.class)
public class PrintNetworkRegressionTest {
    // Bind the controlled receiver to this emulator's private interface, never a live printer.
    private static InetAddress privateAddress() throws Exception {
        for(NetworkInterface nic:Collections.list(NetworkInterface.getNetworkInterfaces())){
            if(!nic.isUp()||nic.isLoopback())continue;
            for(InetAddress address:Collections.list(nic.getInetAddresses()))
                if(address instanceof Inet4Address&&address.isSiteLocalAddress())return address;
        }
        throw new IOException("No emulator private IPv4 interface available.");
    }

    private static String line(InputStream in)throws IOException{
        ByteArrayOutputStream bytes=new ByteArrayOutputStream();
        for(int i=0;i<8192;i++){
            int b=in.read();if(b<0)throw new EOFException("Incomplete HTTP header");
            if(b==10)return bytes.toString("US-ASCII").replaceFirst("\\r$","");
            bytes.write(b);
        }
        throw new IOException("HTTP header too large");
    }

    @Test public void acceptedRequestThenEofIsUnknownAndNeverReplayed()throws Exception{
        InetAddress address=privateAddress();
        final byte[] payload="%PDF-1.4\nsynthetic document fixture".getBytes(StandardCharsets.US_ASCII);
        ExecutorService receiver=Executors.newSingleThreadExecutor();
        try(ServerSocket server=new ServerSocket(0,2,address)){
            server.setSoTimeout(10000);
            Future<Integer> received=receiver.submit(()->{
                try(Socket socket=server.accept()){
                    socket.setSoTimeout(10000);
                    InputStream in=socket.getInputStream();
                    assertEquals("POST /ipp/print HTTP/1.1",line(in));
                    int length=-1;
                    for(int i=0;i<64;i++){
                        String header=line(in);
                        if(header.isEmpty())break;
                        if(header.toLowerCase(Locale.ROOT).startsWith("content-length:"))
                            length=Integer.parseInt(header.substring(15).trim());
                        if(i==63)throw new IOException("Too many headers");
                    }
                    assertTrue("Expected fixed length streaming request",length>payload.length&&length<65536);
                    byte[] body=new byte[length];new DataInputStream(in).readFully(body);
                    assertEquals(2,body[3]&255); // Print-Job
                    assertArrayEquals(payload,Arrays.copyOfRange(body,body.length-payload.length,body.length));
                    // The full request is received, then connection closes without an acknowledgement.
                }
                server.setSoTimeout(2000);
                try(Socket replay=server.accept()){
                    return 2;
                }catch(SocketTimeoutException expected){return 1;}
            });
            final boolean[] pending={false};
            PrintAttempt.Store store=new PrintAttempt.Store(){
                public boolean pending(){return pending[0];}
                public boolean setPending(boolean value){pending[0]=value;return true;}
            };
            PrintAttempt.Gate gate=new PrintAttempt.Gate();
            assertTrue(gate.begin(store));gate.sending(store);
            try{
                Transport.ipp(address.getHostAddress(),server.getLocalPort(),"/ipp/print",false,
                    "","","application/pdf",payload,2,true,new JobOptions(0,100,false,false,0,0));
                fail("No valid acknowledgement must not report accepted");
            }catch(Transport.UncertainOutcome expected){
                assertEquals(PrintAttempt.State.UNKNOWN,gate.finish(store,PrintAttempt.State.UNKNOWN));
                assertFalse(gate.begin(store));
                assertTrue(PrintAttempt.describe(gate.visible(store)).contains("Check the printer and queue"));
            }
            assertEquals("No duplicate submission after EOF",1,received.get(15,TimeUnit.SECONDS).intValue());
        }finally{receiver.shutdownNow();}
    }
}
