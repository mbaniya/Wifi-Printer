package org.wifiprinter.mobile;
import java.io.*;
import java.net.*;
import java.nio.file.*;
import java.util.*;
public class PrinterQA {
 static String mode;
 static int opens,fail,op;
 static class Mock extends HttpURLConnection {
  ByteArrayOutputStream body=new ByteArrayOutputStream();
  Mock(URL u){super(u); opens++;}
  public void connect(){} public boolean usingProxy(){return false;} public void disconnect(){}
  public OutputStream getOutputStream(){return body;}
  public int getResponseCode() throws IOException {
   assert !getInstanceFollowRedirects();
   assert body.toByteArray()[3]==op;
   if(op==8)assert body.toString("ISO-8859-1").contains("job-id");
   if(mode.equals("timeout"))throw new SocketTimeoutException();
   return mode.equals("redirect")?302:mode.equals("denied")?401:200;
  }
  public String getContentType(){return mode.equals("wrongType")?"text/plain":mode.equals("prefix")?"application/ipp-extra":"application/ipp";}
  public InputStream getInputStream() throws IOException {
   ByteArrayOutputStream bytes=new ByteArrayOutputStream();
   DataOutputStream d=new DataOutputStream(bytes);
   d.write(body.toByteArray(),0,8);d.writeByte(1);
   Transport.attr(d,0x47,"attributes-charset","utf-8");
   Transport.attr(d,0x48,"attributes-natural-language","en");
   d.writeByte(2);d.writeByte(0x21);d.writeShort(6);d.writeBytes("job-id");d.writeShort(4);d.writeInt(42);
   Transport.attr(d,0x45,"job-uri","ipp://192.168.1.1/jobs/42");
   d.writeByte(3);
   byte[] b=bytes.toByteArray();
   b[2]=b[3]=0;
   switch(mode){
    case "id":b[7]^=1;break;
    case "version":b[0]=0;break;
    case "unfinished":b=Arrays.copyOf(b,b.length-1);break;
    case "status":b[2]=4;break;
   }
   return new ByteArrayInputStream(b);
  }
 }
 public static void main(String[] a)throws Exception{
  URL.setURLStreamHandlerFactory(protocol->new URLStreamHandler(){
   protected URLConnection openConnection(URL u){throw new AssertionError();}
   protected URLConnection openConnection(URL u,Proxy p){return new Mock(u);}
  });
  for(int operation:new int[]{2,4,8})for(String m:"valid consent redirect denied timeout wrongType id status version unfinished prefix".split(" ")){
   op=operation;mode=m;opens=0;boolean ok=true;
   try{Transport.ipp("192.168.1.1",631,"print",false,"","","application/pdf",op==2?new byte[]{1,2}:null,op,!m.equals("consent"),new JobOptions(0,100,false,false,0,0),op==8?42:null);}
   catch(IOException e){ok=false;}
   boolean pass=ok==m.equals("valid")&&opens==(m.equals("consent")?0:1);
   if(!pass)fail++;
   System.out.println((pass?"PASS ":"FAIL ")+"op="+op+" "+m+" accepted="+ok+" connections="+opens);
  }
  int cases=0;
  for(int n=1;n<=25;n++)for(int i=1;i<=n;i++)for(int j=i;j<=n;j++){
   int[] pages=JobOptions.select(i+"-"+j+","+i,n);
   assert pages.length==j-i+1;
   for(int k=0;k<pages.length;k++)assert pages[k]==i-1+k;
   cases++;
  }
  System.out.println("PASS "+cases+" range combinations");
  RasterPdf w=new RasterPdf(2);
  w.page(Files.readAllBytes(Path.of("red.jpg")),100,200,50,100);
  w.page(Files.readAllBytes(Path.of("blue.jpg")),200,100,100,50);
  Files.write(Path.of("fixture.pdf"),w.finish());
  if(fail>0)throw new AssertionError(fail+" mock cases failed");
 }
}
