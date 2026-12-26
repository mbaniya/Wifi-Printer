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

final class PrintEncoder {
    private final File cache, source;
    private final byte[] input;
    private final boolean pdf;
    PrintEncoder(File cache,byte[] input,File source,boolean pdf){
        this.cache=cache;this.input=input;this.source=source;this.pdf=pdf;
    }
    Matrix fitMatrix(int w,int h,int width,int height,JobOptions layout,int angle,boolean mirror) {
        float pad=width/40f;
        boolean swap=angle%180!=0;
        float zoom=Math.min((width-2*pad)/(swap?h:w),(height-2*pad)/(swap?w:h))*layout.percent/100f;
        Matrix m=new Matrix();
        m.setTranslate(-w/2f,-h/2f);m.postScale(mirror?-zoom:zoom,zoom);
        m.postRotate(angle);m.postTranslate(width/2f,height/2f);return m;
    }
    Bitmap render(int n,int width,int height,boolean enlarge,JobOptions layout)throws Exception{
        Bitmap result=Bitmap.createBitmap(width,height,Bitmap.Config.ARGB_8888);
        result.eraseColor(Color.WHITE);Canvas canvas=new Canvas(result);Paint paint=new Paint(3);
        int angle=layout.rotate?90:0;
        if(input==null){paint.setColor(Color.BLACK);paint.setTextSize(width/20f);canvas.drawText("WiFi Printer — test page",width/30f,height/6f,paint);return result;}
        if(pdf){
            try(PdfRenderer r=new PdfRenderer(ParcelFileDescriptor.open(source,ParcelFileDescriptor.MODE_READ_ONLY));PdfRenderer.Page page=r.openPage(n)){
                Matrix m=fitMatrix(page.getWidth(),page.getHeight(),width,height,layout,angle,false);
                page.render(result,null,m,PdfRenderer.Page.RENDER_MODE_FOR_PRINT);
                if(enlarge){
                    int[] line=new int[width];int left=width,top=height,right=-1,bottom=-1;
                    for(int y=0;y<height;y++){
                        result.getPixels(line,0,width,0,y,width,1);
                        for(int x=0;x<width;x++){
                            int v=line[x];
                            if(Color.red(v)<245||Color.green(v)<245||Color.blue(v)<245){
                                left=Math.min(left,x);right=Math.max(right,x);top=Math.min(top,y);bottom=Math.max(bottom,y);
                            }
                        }
                    }
                    if(right-left>=3&&bottom-top>=3){
                        float pad=width/40f;
                        float zoom=Math.min(12f,Math.min((width-2*pad)/(right-left+1),(height-2*pad)/(bottom-top+1))*layout.percent/108f);
                        if(zoom>1.12f){
                            result.eraseColor(Color.WHITE);m.postScale(zoom,zoom);
                            m.postTranslate(width/2f-(left+right+1)*zoom/2f,height/2f-(top+bottom+1)*zoom/2f);
                            page.render(result,null,m,PdfRenderer.Page.RENDER_MODE_FOR_PRINT);
                        }
                    }
                }
            }
        }else{
            BitmapFactory.Options o=new BitmapFactory.Options();o.inJustDecodeBounds=true;
            BitmapFactory.decodeByteArray(input,0,input.length,o);o.inSampleSize=1;
            while(Math.max(o.outWidth,o.outHeight)/o.inSampleSize>Math.max(1000,Math.max(width,height)))o.inSampleSize*=2;
            o.inJustDecodeBounds=false;Bitmap b=BitmapFactory.decodeByteArray(input,0,input.length,o);
            if(b==null)throw new IOException("Cannot decode photo");
            boolean flip=false;
            try{
                android.media.ExifInterface exif=new android.media.ExifInterface(new ByteArrayInputStream(input));
                int orientation=exif.getAttributeInt(android.media.ExifInterface.TAG_ORIENTATION,1);
                if(orientation>=1&&orientation<=8){
                    angle+=new int[]{0,0,0,180,180,270,90,90,270}[orientation];
                    flip=orientation==2||orientation==4||orientation==5||orientation==7;
                }
            }catch(IOException ignored){}
            canvas.drawBitmap(b,fitMatrix(b.getWidth(),b.getHeight(),width,height,layout,angle,flip),paint);
            b.recycle();
        }
        return result;
    }
    byte[] encode(int[] selected,int count,int mode,boolean enlarge,JobOptions layout)throws Exception{
        if(mode==0){
            PdfDocument out=new PdfDocument();int w=layout.width(),h=layout.height();
            try{
                int n=0;
                for(int copy=0;copy<count;copy++)for(int index:selected){
                    Bitmap b=render(index,2*w,2*h,enlarge,layout);
                    PdfDocument.Page p=out.startPage(new PdfDocument.PageInfo.Builder(w,h,++n).create());
                    try{p.getCanvas().drawBitmap(b,null,new Rect(0,0,w,h),new Paint(3));}
                    finally{out.finishPage(p);b.recycle();}
                }
                ByteArrayOutputStream bytes=new ByteArrayOutputStream();out.writeTo(bytes);
                if(bytes.size()>48*1024*1024)throw new IOException("Job too large");
                byte[] data=bytes.toByteArray();
                verifyPdf(data,selected.length*count,w,h);
                return data;
            }finally{out.close();}
        }
        boolean gray=mode==6||mode==7, standard=mode==3||mode==4;
        int w=layout.pixelWidth(gray),ht=layout.pixelHeight(gray),stride=(w+7)/8;
        ByteArrayOutputStream out=new ByteArrayOutputStream();
        File f=standard?null:File.createTempFile("print",".prn",cache);
        long handle=0;
        try{
            if(!standard){handle=Brother.open(f.getPath());if(handle==0)throw new IOException("Cannot open encoder");}
            int[] row=new int[w],matrix={0,8,2,10,12,4,14,6,3,11,1,9,15,7,13,5};
            for(int copy=0;copy<count;copy++)for(int index:selected){
                Bitmap b=render(index,w,ht,enlarge,layout);
                byte[] bits=new byte[(gray?w:stride)*ht];
                for(int y=0;y<ht;y++){
                    b.getPixels(row,0,w,0,y,w,1);
                    for(int x=0;x<w;x++){
                        int p=row[x];int value=(Color.red(p)*77+Color.green(p)*150+Color.blue(p)*29)>>8;
                        if(gray)bits[y*w+x]=(byte)value;
                        else if(value<8+16*matrix[(y&3)*4+(x&3)])bits[y*stride+x/8]|=(byte)(128>>(x&7));
                    }
                }
                b.recycle();
                if(standard)StandardRaster.write(out,bits,w,ht,stride,mode,layout);
                else if(gray?!Brother.gray(handle,bits,w,ht,layout.paper,mode==7,selected.length*count):
                    !Brother.page(handle,bits,ht,stride,300,layout.paper,layout.economy))throw new IOException("Raster encoding failed");
                if((standard?out.size():f.length())>48*1024*1024)throw new IOException("Job too large. Split the file.");
            }
            if(standard){
                byte[] data=out.toByteArray();
                StandardRaster.validate(data,w,ht,stride,mode,layout,selected.length*count);
                return data;
            }
            boolean ok=Brother.finish(handle);handle=0;if(!ok)throw new IOException("Cannot finish job");
            try(FileInputStream in=new FileInputStream(f)){return Transport.read(in,48*1024*1024);}
        }finally{if(handle!=0)Brother.cancel(handle);if(f!=null)f.delete();}
    }
    void verifyPdf(byte[] data,int expectedPages,int width,int height)throws IOException{
        if(data.length<8||!new String(data,0,5,java.nio.charset.StandardCharsets.US_ASCII).equals("%PDF-"))
            throw new IOException("Invalid generated PDF header");
        File check=File.createTempFile("preflight",".pdf",cache);
        try{
            try(FileOutputStream file=new FileOutputStream(check)){file.write(data);}
            try(PdfRenderer renderer=new PdfRenderer(ParcelFileDescriptor.open(check,ParcelFileDescriptor.MODE_READ_ONLY))){
                if(renderer.getPageCount()!=expectedPages)throw new IOException("Invalid generated PDF page count");
                for(int i=0;i<expectedPages;i++)try(PdfRenderer.Page page=renderer.openPage(i)){
                    if(page.getWidth()!=width||page.getHeight()!=height)throw new IOException("Invalid generated PDF page dimensions");
                }
            }
        }finally{check.delete();}
    }
}
