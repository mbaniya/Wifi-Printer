package org.wifiprinter.mobile;

import android.app.Instrumentation;
import android.content.*;
import android.content.pm.*;
import android.graphics.*;
import android.graphics.pdf.PdfDocument;
import android.net.Uri;
import android.view.View;
import androidx.core.content.FileProvider;
import androidx.test.ext.junit.runners.AndroidJUnit4;
import androidx.test.platform.app.InstrumentationRegistry;
import java.io.*;
import org.junit.Test;
import org.junit.runner.RunWith;
import static org.junit.Assert.*;

@RunWith(AndroidJUnit4.class)
public class ReviewIntegrationTest {
    private final Instrumentation instrumentation=InstrumentationRegistry.getInstrumentation();
    private final Context context=instrumentation.getTargetContext();

    @Test public void protectedPrintService(){
        Intent query=new Intent("android.printservice.PrintService").setPackage(context.getPackageName());
        java.util.List<ResolveInfo> matches=context.getPackageManager().queryIntentServices(query,0);
        assertEquals(1,matches.size());
        ServiceInfo service=matches.get(0).serviceInfo;
        assertTrue(service.exported);
        assertEquals("android.permission.BIND_PRINT_SERVICE",service.permission);
    }
    @Test public void viewPdf()throws Exception{open(false);}
    @Test public void sharePhoto()throws Exception{open(true);}
    private void open(boolean photo)throws Exception{
        File folder=new File(context.getCacheDir(),"camera");
        assertTrue(folder.isDirectory()||folder.mkdirs());
        File file=File.createTempFile("review",photo?".jpg":".pdf",folder);
        try(FileOutputStream output=new FileOutputStream(file)){
            if(photo){
                Bitmap b=Bitmap.createBitmap(200,300,Bitmap.Config.ARGB_8888);
                b.eraseColor(Color.CYAN);
                assertTrue(b.compress(Bitmap.CompressFormat.JPEG,90,output));
                b.recycle();
            }else{
                PdfDocument pdf=new PdfDocument();
                try{
                    PdfDocument.Page page=pdf.startPage(new PdfDocument.PageInfo.Builder(300,400,1).create());
                    page.getCanvas().drawColor(Color.BLUE);
                    pdf.finishPage(page);
                    pdf.writeTo(output);
                }finally{pdf.close();}
            }
        }
        Uri uri=FileProvider.getUriForFile(context,context.getPackageName()+".capture",file);
        Intent intent=new Intent(photo?Intent.ACTION_SEND:Intent.ACTION_VIEW).setPackage(context.getPackageName());
        if(photo)intent.setType("image/jpeg").putExtra(Intent.EXTRA_STREAM,uri);
        else intent.setDataAndType(uri,"application/pdf");
        intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK|Intent.FLAG_ACTIVITY_CLEAR_TASK|Intent.FLAG_GRANT_READ_URI_PERMISSION);
        assertNotNull(intent.resolveActivity(context.getPackageManager()));
        intent.setClass(context,MainActivity.class);
        MainActivity screen=(MainActivity)instrumentation.startActivitySync(intent);
        try{
            instrumentation.waitForIdleSync();
            assertEquals(View.VISIBLE,screen.documentPanel.getVisibility());
            assertEquals(1,screen.pages);
            assertEquals(!photo,screen.pdf);
            assertNotNull(screen.preview.getDrawable());
            assertFalse(screen.busy);
        }finally{instrumentation.runOnMainSync(screen::finish);file.delete();}
    }
}
