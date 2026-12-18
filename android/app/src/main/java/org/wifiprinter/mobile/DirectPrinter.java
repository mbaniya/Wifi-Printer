package org.wifiprinter.mobile;

import android.app.*;
import android.bluetooth.*;
import android.content.*;
import android.content.pm.PackageManager;
import android.hardware.usb.*;
import android.os.Build;
import java.io.*;
import java.util.*;

final class DirectPrinter {
    interface Selection { void use(String address,String label); }
    private static UsbInterface printer(UsbDevice d) {
        for(int i=0;i<d.getInterfaceCount();i++){
            UsbInterface f=d.getInterface(i);
            if(f.getInterfaceClass()==UsbConstants.USB_CLASS_PRINTER &&
               (f.getInterfaceProtocol()==1||f.getInterfaceProtocol()==2) && out(f)!=null) return f;
        }
        return null;
    }
    private static UsbEndpoint out(UsbInterface f) {
        for(int i=0;i<f.getEndpointCount();i++){
            UsbEndpoint e=f.getEndpoint(i);
            if(e.getDirection()==UsbConstants.USB_DIR_OUT && e.getType()==UsbConstants.USB_ENDPOINT_XFER_BULK) return e;
        }
        return null;
    }
    static void pick(Activity a,boolean usb,Selection selection)throws IOException{
        ArrayList<String> labels=new ArrayList<>(),addresses=new ArrayList<>();
        if(usb){
            UsbManager manager=a.getSystemService(UsbManager.class);
            if(manager!=null)for(UsbDevice d:manager.getDeviceList().values()){
                if(printer(d)==null)continue;
                labels.add("USB · "+d.getProductName()+" · "+d.getDeviceName());
                addresses.add(d.getDeviceName());
            }
        }else{
            if(Build.VERSION.SDK_INT>=31 && a.checkSelfPermission(android.Manifest.permission.BLUETOOTH_CONNECT)!=PackageManager.PERMISSION_GRANTED){
                a.requestPermissions(new String[]{android.Manifest.permission.BLUETOOTH_CONNECT},12);
                return;
            }
            BluetoothAdapter adapter=BluetoothAdapter.getDefaultAdapter();
            if(adapter==null||!adapter.isEnabled())throw new IOException("Enable Bluetooth and pair the printer first.");
            for(BluetoothDevice d:adapter.getBondedDevices()){
                if(d.getType()==BluetoothDevice.DEVICE_TYPE_LE)continue;
                labels.add(d.getName()+" · "+d.getAddress());addresses.add(d.getAddress());
            }
        }
        if(labels.isEmpty())throw new IOException(usb?"Connect a USB printer-class device with an OTG adapter.":"Pair a Bluetooth Classic SPP printer in Settings first.");
        new AlertDialog.Builder(a).setTitle(usb?"USB printers":"Select a paired SPP printer")
            .setItems(labels.toArray(new String[0]),(dialog,i)->{
                String address=addresses.get(i);
                if(usb){
                    UsbManager m=a.getSystemService(UsbManager.class);
                    UsbDevice d=m.getDeviceList().get(address);
                    if(d==null)return;
                    if(!m.hasPermission(d))m.requestPermission(d,PendingIntent.getBroadcast(a,0,
                       new Intent(a.getPackageName()+".USB_PERMISSION").setPackage(a.getPackageName()),PendingIntent.FLAG_IMMUTABLE));
                }
                selection.use(address,labels.get(i));
            }).setNegativeButton("Cancel",null).show();
    }
    static void send(Context context,boolean usb,String address,byte[] data)throws IOException{
        if(!usb){
            if(Build.VERSION.SDK_INT>=31 && context.checkSelfPermission(android.Manifest.permission.BLUETOOTH_CONNECT)!=PackageManager.PERMISSION_GRANTED)
                throw new IOException("Grant Nearby devices permission and select the paired printer again.");
            try{
            BluetoothAdapter adapter=BluetoothAdapter.getDefaultAdapter();
            if(adapter==null)throw new IOException("Bluetooth unavailable.");
            BluetoothDevice device=adapter.getRemoteDevice(address);
            if(device.getBondState()!=BluetoothDevice.BOND_BONDED)throw new IOException("Pair this printer first.");
            try(BluetoothSocket socket=device.createRfcommSocketToServiceRecord(UUID.fromString("00001101-0000-1000-8000-00805f9b34fb"))){
                socket.connect();
                if(data!=null){OutputStream o=socket.getOutputStream();o.write(data);o.flush();}
            }
            }catch(SecurityException e){
                throw new IOException("Bluetooth permission was revoked. Check the printer before retrying.",e);
            }
            return;
        }
        UsbManager m=context.getSystemService(UsbManager.class);
        UsbDevice device=m==null?null:m.getDeviceList().get(address);
        if(device==null||!m.hasPermission(device))throw new IOException("Select the connected USB printer and grant permission.");
        UsbInterface iface=printer(device);
        if(iface==null)throw new IOException("No supported USB printer interface.");
        UsbDeviceConnection conn=m.openDevice(device);
        if(conn==null)throw new IOException("USB device unavailable.");
        try{
            if(!conn.claimInterface(iface,false))throw new IOException("Printer is in use.");
            try{
                UsbEndpoint ep=out(iface);
                for(int pos=0;data!=null&&pos<data.length;){
                    int sent=conn.bulkTransfer(ep,data,pos,Math.min(16384,data.length-pos),15000);
                    if(sent<=0)throw new IOException("USB transfer stopped.");
                    pos+=sent;
                }
            }finally{conn.releaseInterface(iface);}
        }finally{conn.close();}
    }
}
