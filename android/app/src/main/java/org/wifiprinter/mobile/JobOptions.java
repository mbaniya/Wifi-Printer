package org.wifiprinter.mobile;
import java.io.IOException;
import java.util.*;

final class JobOptions {
    final int paper, percent, sides, color;
    final boolean rotate, economy;
    JobOptions(int paper,int percent,boolean rotate,boolean economy,int sides,int color) {
        this.paper=paper; this.percent=percent; this.rotate=rotate;
        this.economy=economy; this.sides=sides; this.color=color;
    }
    int width(){return new int[]{595,612,420}[paper];}
    int height(){return new int[]{842,792,595}[paper];}
    int pixelWidth(boolean full){return full ? new int[]{2480,2550,1748}[paper] : (width()-16)*300/72;}
    int pixelHeight(boolean full){return full ? new int[]{3507,3300,2480}[paper] : (height()-24)*300/72;}
    int pcl(){return new int[]{26,2,25}[paper];}
    String media(){return new String[]{"iso_a4_210x297mm","na_letter_8.5x11in","iso_a5_148x210mm"}[paper];}
    String edges(){return new String[]{"","one-sided","two-sided-long-edge","two-sided-short-edge"}[sides];}
    String colour(){return new String[]{"","color","monochrome"}[color];}

    static int[] select(String ranges, int count) throws IOException {
        TreeSet<Integer> set=new TreeSet<>();
        if (ranges.isEmpty()) ranges="1-"+count;
        for (String part:ranges.split(",",-1)) {
            String[] pair=part.trim().split("-",-1);
            try {
                int first=Integer.parseInt(pair[0].trim());
                int last=pair.length==1?first:Integer.parseInt(pair[1].trim());
                if(first<1||last>count||first>last||pair.length>2) throw new NumberFormatException();
                for(int n=first;n<=last;n++) set.add(n-1);
            } catch(NumberFormatException e) {throw new IOException("Choose valid pages, for example 1,3-5.");}
        }
        return set.stream().mapToInt(Integer::intValue).toArray();
    }
    static int[] subset(int[] selected,int[][] requested) {
        ArrayList<Integer> pages=new ArrayList<>();
        for(int i=0;i<selected.length;i++) {
            for(int[] range:requested) if(i>=range[0] && i<=range[1]) { pages.add(selected[i]); break; }
        }
        return pages.stream().mapToInt(Integer::intValue).toArray();
    }
    static int suggest(String formats,String model){
        Set<String> available = new HashSet<>();
        for(String f:formats.toLowerCase(Locale.ROOT).split(",")) available.add(f.trim());
        if(model.toLowerCase(Locale.ROOT).replace('_',' ').matches(".*\\bbrother\\b.*\\bdcp[\\s-]*151[028x]\\b.*")) return 2;
        if(available.contains("application/pdf")) return 0;
        if(available.contains("application/postscript")) return 4;
        if(available.contains("application/vnd.hp-pcl")) return 3;
        if(available.contains("image/pwg-raster")) return 6;
        if(available.contains("image/urf")) return 7;
        return 5;
    }
}
