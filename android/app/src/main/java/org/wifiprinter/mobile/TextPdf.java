package org.wifiprinter.mobile;

import android.content.Context;
import com.tom_roush.pdfbox.android.PDFBoxResourceLoader;
import com.tom_roush.pdfbox.cos.*;
import com.tom_roush.pdfbox.io.MemoryUsageSetting;
import com.tom_roush.pdfbox.multipdf.PDFCloneUtility;
import com.tom_roush.pdfbox.pdmodel.*;
import com.tom_roush.pdfbox.pdmodel.common.PDRectangle;
import com.tom_roush.pdfbox.text.PDFTextStripper;
import java.io.*;
import java.util.*;

/** Copies page content and resources, not document-level interactive structures. */
final class TextPdf {
    static final int LIMIT=48*1024*1024;
    static byte[] assemble(Context context,List<File> files,List<Integer> indices)throws IOException{
        if(files.isEmpty()||files.size()!=indices.size()||files.size()>40)throw new IOException("Select 1–40 pages.");
        PDFBoxResourceLoader.init(context.getApplicationContext());
        Map<File,PDDocument> opened=new LinkedHashMap<>();
        List<String> expected=new ArrayList<>();
        try(PDDocument result=new PDDocument(memory(context))){
            PDFCloneUtility clone=new PDFCloneUtility(result);
            for(int i=0;i<files.size();i++){
                if(Thread.currentThread().isInterrupted())throw new IOException("Canceled.");
                File file=files.get(i);PDDocument source=opened.get(file);
                if(source==null){
                    if(file.length()<1||file.length()>32*1024*1024)throw new IOException("Invalid source size.");
                    source=PDDocument.load(file,memory(context));opened.put(file,source);
                    if(source.isEncrypted()||!source.getCurrentAccessPermission().canExtractContent())throw new IOException("Choose an unrestricted, unencrypted PDF.");
                }
                int index=indices.get(i);if(index<0||index>=source.getNumberOfPages())throw new IOException("Invalid page.");
                PDPage original=source.getPage(index);
                // Only copy page geometry, drawing streams and resources. Do not clone the page tree,
                // annotations, actions, forms, signatures, attachments or document scripts.
                COSDictionary page=new COSDictionary();page.setItem(COSName.TYPE,COSName.PAGE);
                for(COSName key:new COSName[]{COSName.CONTENTS,COSName.GROUP}){
                    COSBase value=original.getCOSObject().getDictionaryObject(key);
                    if(value!=null)page.setItem(key,clone.cloneForNewDocument(value));
                }
                if(original.getResources()!=null)page.setItem(COSName.RESOURCES,clone.cloneForNewDocument(original.getResources().getCOSObject()));
                PDPage copied=new PDPage(page);
                copied.setMediaBox(rect(original.getMediaBox()));copied.setCropBox(rect(original.getCropBox()));
                copied.setRotation(original.getRotation());copied.setUserUnit(original.getUserUnit());
                result.addPage(copied);
                expected.add(pageText(source,index));
            }
            ByteArrayOutputStream bytes=new ByteArrayOutputStream();
            result.save(new FilterOutputStream(bytes){
                int count;
                @Override public void write(int b)throws IOException{if(count>=LIMIT)throw new IOException("Output exceeds 48 MB.");out.write(b);count++;}
                @Override public void write(byte[] b,int off,int len)throws IOException{if(len>LIMIT-count)throw new IOException("Output exceeds 48 MB.");out.write(b,off,len);count+=len;}
            });
            byte[] data=bytes.toByteArray();
            try(PDDocument check=PDDocument.load(new ByteArrayInputStream(data),memory(context))){
                if(check.getNumberOfPages()!=expected.size())throw new IOException("Page count validation failed.");
                for(int i=0;i<expected.size();i++)if(!expected.get(i).equals(pageText(check,i)))throw new IOException("Text preservation check failed for page "+(i+1)+".");
            }
            return data;
        }finally{for(PDDocument d:opened.values())try{d.close();}catch(IOException ignored){}}
    }
    static MemoryUsageSetting memory(Context c){return MemoryUsageSetting.setupMixed(8L*1024*1024,96L*1024*1024).setTempDir(c.getCacheDir());}
    private static PDRectangle rect(PDRectangle r){return new PDRectangle(r.getLowerLeftX(),r.getLowerLeftY(),r.getWidth(),r.getHeight());}
    private static String pageText(PDDocument doc,int index)throws IOException{
        PDFTextStripper stripper=new PDFTextStripper();stripper.setStartPage(index+1);stripper.setEndPage(index+1);
        String text=stripper.getText(doc);if(text.length()>500000)throw new IOException("Page text exceeds validation limit.");
        return text.replaceAll("\\s+"," ").trim();
    }
}
