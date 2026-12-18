package org.wifiprinter.mobile;

import java.io.IOException;

public final class PrintAttemptTest {
    private static final class MemoryStore implements PrintAttempt.Store {
        boolean pending,failWrite,changeDespiteFailure;
        public boolean pending(){return pending;}
        public boolean setPending(boolean value){if(failWrite){if(changeDespiteFailure)pending=value;return false;}pending=value;return true;}
    }
    static void check(boolean condition){if(!condition)throw new AssertionError();}
    public static void main(String[] args)throws Exception {
        MemoryStore store=new MemoryStore();
        PrintAttempt.Gate gate=new PrintAttempt.Gate();
        check(gate.begin(store));
        check(gate.visible(store)==PrintAttempt.State.PREPARING&&!gate.begin(store));
        gate.sending(store);
        check(gate.visible(store)==PrintAttempt.State.SENDING&&store.pending());
        // A new process has no in-memory lock, but durable marker is still present.
        PrintAttempt.Gate restarted=new PrintAttempt.Gate();
        check(restarted.visible(store)==PrintAttempt.State.UNKNOWN&&!restarted.begin(store));
        check(!gate.acknowledgeUnknown(store));
        check(gate.finish(store,PrintAttempt.State.UNKNOWN)==PrintAttempt.State.UNKNOWN);
        check(!gate.begin(store));
        check(PrintAttempt.describe(PrintAttempt.State.UNKNOWN).contains("Check the printer"));
        check(gate.acknowledgeUnknown(store)&&gate.available(store));
        check(gate.begin(store));
        gate.sending(store);
        check(gate.finish(store,PrintAttempt.State.ACCEPTED)==PrintAttempt.State.ACCEPTED);
        check(gate.available(store)&&!store.pending());
        check(gate.begin(store));
        store.failWrite=true;
        try{gate.sending(store);throw new AssertionError("Unpersisted submission permitted");}catch(IOException expected){}
        check(gate.finish(store,PrintAttempt.State.FAILED)==PrintAttempt.State.FAILED);
        store.failWrite=false;
        check(gate.begin(store));gate.sending(store);store.failWrite=true;store.changeDespiteFailure=true;
        check(gate.finish(store,PrintAttempt.State.COMPLETED)==PrintAttempt.State.UNKNOWN);
        check(!gate.begin(store)&&!gate.acknowledgeUnknown(store));
        check(gate.visible(store)==PrintAttempt.State.UNKNOWN);
        for(int n:new int[]{-1,3,4,6})check(PrintAttempt.fromIpp(n)==PrintAttempt.State.ACCEPTED);
        check(PrintAttempt.fromIpp(5)==PrintAttempt.State.PROCESSING);
        check(PrintAttempt.fromIpp(7)==PrintAttempt.State.CANCELLED);
        check(PrintAttempt.fromIpp(8)==PrintAttempt.State.FAILED);
        check(PrintAttempt.fromIpp(9)==PrintAttempt.State.COMPLETED);
        check(PrintAttempt.copies(true,0)==1&&PrintAttempt.copies(true,10)==1&&PrintAttempt.copies(false,7)==7);
        System.out.println("PASS print-state transitions, persistent uncertainty, duplicate guard, failed persistence and test-page copy cap");
    }
}
