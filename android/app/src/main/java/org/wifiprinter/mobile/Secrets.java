package org.wifiprinter.mobile;
import android.content.Context;
import android.security.keystore.*;
import android.util.Base64;
import java.security.KeyStore;
import javax.crypto.*;
import javax.crypto.spec.GCMParameterSpec;
final class Secrets {
    private static javax.crypto.SecretKey key()throws Exception{
        KeyStore ks=KeyStore.getInstance("AndroidKeyStore");ks.load(null);
        if(!ks.containsAlias("printer-password")){KeyGenerator g=KeyGenerator.getInstance("AES","AndroidKeyStore");g.init(new KeyGenParameterSpec.Builder("printer-password",KeyProperties.PURPOSE_ENCRYPT|KeyProperties.PURPOSE_DECRYPT).setBlockModes(KeyProperties.BLOCK_MODE_GCM).setEncryptionPaddings(KeyProperties.ENCRYPTION_PADDING_NONE).build());g.generateKey();}
        return (javax.crypto.SecretKey)ks.getKey("printer-password",null);
    }
    static void save(Context c,String id,String endpoint,String password)throws Exception{
        Cipher x=Cipher.getInstance("AES/GCM/NoPadding");x.init(Cipher.ENCRYPT_MODE,key());x.updateAAD(endpoint.getBytes(java.nio.charset.StandardCharsets.UTF_8));
        c.getSharedPreferences("secret"+id,0).edit().putString("iv",Base64.encodeToString(x.getIV(),2)).putString("data",Base64.encodeToString(x.doFinal(password.getBytes(java.nio.charset.StandardCharsets.UTF_8)),2)).apply();
    }
    static String load(Context c,String id,String endpoint){try{android.content.SharedPreferences p=c.getSharedPreferences("secret"+id,0);Cipher x=Cipher.getInstance("AES/GCM/NoPadding");x.init(Cipher.DECRYPT_MODE,key(),new GCMParameterSpec(128,Base64.decode(p.getString("iv",""),2)));x.updateAAD(endpoint.getBytes(java.nio.charset.StandardCharsets.UTF_8));return new String(x.doFinal(Base64.decode(p.getString("data",""),2)),java.nio.charset.StandardCharsets.UTF_8);}catch(Exception e){return "";}}
    static void clear(Context c,String id){c.getSharedPreferences("secret"+id,0).edit().clear().apply();}
}
