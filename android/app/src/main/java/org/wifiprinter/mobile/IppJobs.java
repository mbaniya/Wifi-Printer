package org.wifiprinter.mobile;

import java.io.*;
import java.nio.charset.StandardCharsets;
import java.util.*;

final class IppJobs {
    static final class Entry {
        final int id,state;final String name;
        Entry(int id,int state,String name){this.id=id;this.state=state;this.name=name;}
        boolean cancellable(){return state>=3&&state<=6;}
        String status(){switch(state){case 3:return "Pending";case 4:return "Held";case 5:return "Processing";case 6:return "Stopped";case 7:return "Canceled";case 8:return "Aborted";case 9:return "Completed";default:return "Unknown";}}
        String label(){return name+" · #"+id+" · "+status();}
    }
    static List<Entry> parse(byte[] response)throws IOException {
        if(response.length<9||((response[0]&255)!=1&&(response[0]&255)!=2))throw new IOException("Invalid IPP response.");
        List<Entry> result=new ArrayList<>();
        DataInputStream d=new DataInputStream(new ByteArrayInputStream(response,8,response.length-8));
        int group=0,id=-1,state=-1;String name="",key="";boolean end=false;
        while(d.available()>0){
            int tag=d.readUnsignedByte();
            if(tag<16){
                if(group==2&&id>0)result.add(new Entry(id,state,name.isEmpty()?"Print job":name));
                group=tag;id=-1;state=-1;name="";key="";
                if(tag==3){end=true;break;}
                continue;
            }
            int n=d.readUnsignedShort();byte[] nb=new byte[n];d.readFully(nb);if(n>0)key=new String(nb,StandardCharsets.UTF_8);
            int v=d.readUnsignedShort();byte[] vb=new byte[v];d.readFully(vb);
            if(group!=2)continue;
            if(key.equals("job-id")&&tag==0x21&&v==4)id=new DataInputStream(new ByteArrayInputStream(vb)).readInt();
            if(key.equals("job-state")&&tag==0x23&&v==4)state=new DataInputStream(new ByteArrayInputStream(vb)).readInt();
            if(key.equals("job-name")&&v<=1024)name=new String(vb,StandardCharsets.UTF_8);
        }
        if(!end)throw new IOException("Incomplete IPP response.");
        Set<Integer> ids=new HashSet<>();for(Entry e:result)if(!ids.add(e.id))throw new IOException("Ambiguous job IDs.");
        return result;
    }
}
