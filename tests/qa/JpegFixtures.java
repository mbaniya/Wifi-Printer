package org.wifiprinter.mobile;
import java.awt.Color;
import java.awt.Graphics2D;
import java.awt.image.BufferedImage;
import java.io.File;
import javax.imageio.ImageIO;
final class JpegFixtures{
    public static void main(String[] args)throws Exception{
        image(100,200,Color.RED,"red.jpg");image(200,100,Color.BLUE,"blue.jpg");
    }
    static void image(int w,int h,Color color,String path)throws Exception{
        BufferedImage img=new BufferedImage(w,h,BufferedImage.TYPE_INT_RGB);
        Graphics2D g=img.createGraphics();try{g.setColor(color);g.fillRect(0,0,w,h);}finally{g.dispose();}
        if(!ImageIO.write(img,"jpeg",new File(path)))throw new IllegalStateException("JPEG writer unavailable");
    }
}
