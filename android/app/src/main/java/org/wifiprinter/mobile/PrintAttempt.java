package org.wifiprinter.mobile;

import java.io.IOException;

/** A single direct print attempt. Never infer physical completion from a successful write. */
final class PrintAttempt {
    enum State {
        PREPARING("Preparing"), SENDING("Sending"), ACCEPTED("Accepted"),
        PROCESSING("Processing"), COMPLETED("Completed"), CANCELLED("Cancelled"),
        FAILED("Failed"), UNKNOWN("Unknown outcome");
        final String label;
        State(String label) { this.label=label; }
    }

    static State fromIpp(int state) {
        switch(state) {
            case 5: return State.PROCESSING;
            case 7: return State.CANCELLED;
            case 8: return State.FAILED;
            case 9: return State.COMPLETED;
            default: return State.ACCEPTED; // Valid Print-Job acknowledgement; state can be absent.
        }
    }

    static String describe(State state) {
        switch(state) {
            case UNKNOWN: return "Unknown outcome · This job may already be printing. Check the printer and queue before authorizing any new print.";
            case ACCEPTED: return "Accepted · Printer/server acknowledged the job. Check the queue for completion.";
            case PROCESSING: return "Processing · Printer reports the job is processing.";
            case COMPLETED: return "Completed · As reported by the printer.";
            case CANCELLED: return "Cancelled · As reported by the printer.";
            case FAILED: return "Failed · No successful print acknowledgement.";
            default: return state.label+"…";
        }
    }

    /** Durable marker: do not hand a job to a transport before this is committed. */
    interface Store {
        boolean pending();
        boolean setPending(boolean value);
    }

    /** Process-wide lock, including concurrent activities and configuration changes. */
    static final class Gate {
        private State active;
        private boolean blocked; // A failed durable clear can still change in-memory SharedPreferences.
        synchronized boolean available(Store store) { return active==null&&!blocked&&!store.pending(); }
        synchronized State visible(Store store) { return active!=null?active:blocked||store.pending()?State.UNKNOWN:null; }
        synchronized boolean begin(Store store) {
            if(!available(store))return false;
            active=State.PREPARING;
            return true;
        }
        synchronized void sending(Store store) throws IOException {
            if(active!=State.PREPARING)throw new IOException("No print is preparing.");
            if(!store.setPending(true))throw new IOException("Could not save print safety marker. Nothing sent.");
            active=State.SENDING;
        }
        synchronized State finish(Store store,State outcome) {
            if(active==null)throw new IllegalStateException("No active print.");
            if(outcome==State.PREPARING||outcome==State.SENDING)throw new IllegalArgumentException("Not an outcome.");
            if(outcome!=State.UNKNOWN&&store.pending()&&!store.setPending(false))outcome=State.UNKNOWN;
            // The pending marker remains until a person checks the physical printer/queue.
            blocked=outcome==State.UNKNOWN;
            active=null;
            return outcome;
        }
        synchronized boolean acknowledgeUnknown(Store store) {
            if(active!=null||!blocked&&!store.pending()||!store.setPending(false))return false;
            blocked=false;
            return true;
        }
    }

    static int copies(boolean testPage,int requested) { return testPage?1:requested; }
}
