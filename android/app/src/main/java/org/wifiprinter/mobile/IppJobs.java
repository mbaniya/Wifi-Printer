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
        Transport.Response decoded=Transport.Response.parse(response);
        if(decoded.status>2)throw new IOException("IPP job query did not succeed.");
        decoded.validateOperation(10,null);
        List<Entry> result=new ArrayList<>();
        for(Transport.Response.Group group:decoded.jobGroups()){
            int id=group.unique("job-id",0x21,true).integer();
            Transport.Response.Attribute state=group.unique("job-state",0x23,false);
            String name="Print job";
            for(Transport.Response.Attribute attr:group.attrs){
                if(!attr.name.equals("job-name"))continue;
                if(attr.tag==0x42&&!attr.text().isEmpty())name=attr.text();
                // nameWithLanguage uses language/text subfields; decode only its text.
                if(attr.tag==0x36){
                    byte[] v=attr.value;
                    int size=(v[0]&255)*256+(v[1]&255);
                    String text=new String(v,4+size,v.length-4-size,StandardCharsets.UTF_8);
                    if(!text.isEmpty())name=text;
                }
                break;
            }
            result.add(new Entry(id,state==null?-1:state.integer(),name));
        }
        return result;
    }
}
