using System;
using System.IO;
using System.Windows;
using System.Windows.Controls;
using System.Windows.Media;
using System.Windows.Media.Imaging;

partial class Main {
 bool notice;

 void CreateHud(int w,int h){
   CloseHud();
   shown=DateTime.UtcNow;
   var area=SystemParameters.WorkArea;
   pill=new Canvas{Width=w,Height=h,Background=Brushes.Transparent};
   hud=new Window{WindowStyle=WindowStyle.None,ResizeMode=ResizeMode.NoResize,AllowsTransparency=true,Background=Brushes.Transparent,Topmost=true,ShowActivated=false,ShowInTaskbar=false,Width=w,Height=h,Left=area.Left+(area.Width-w)/2,Top=area.Top+9,Content=pill};
   Box(pill,0,0,w,h,"000000",h/2);
   if(testing){hud.Left=-12000;hud.Top=-12000;hud.Topmost=false;}
 }

 bool HasSpeech(Entry entry){
   if(entry!=null)return true;
   const string message="Речь не обнаружена";
   int h=new[]{30,34,40}[cfg.Size];
   CreateHud(190,h);
   notice=true;
   hud.Title=message;
   hud.IsHitTestVisible=false;
   for(int i=0;i<5;i++){
     int bar=new[]{5,11,17,11,5}[i];
     Box(pill,14+i*4,(h-bar)/2.0,2.5,bar,i<2?"8D8AFF":"C397FF",1.25);
   }
   L(pill,message,38,0,144,h,13,false,"F3F3F6",true);
   hud.Show();
   return false;
 }

 void TestNotice(Entry silence,string folder){
   int saved=cfg.Size;
   for(int i=0;i<3;i++){
     cfg.Size=i;
     if(HasSpeech(silence)||!notice||hud.ShowActivated||hud.ShowInTaskbar||bars.Count!=0)
       throw new Exception("Silent recording HUD");
     pill.UpdateLayout();
     int pct=100+25*i;
     double scale=pct/100.0;
     var bitmap=new RenderTargetBitmap((int)Math.Ceiling(pill.Width*scale),(int)Math.Ceiling(pill.Height*scale),96*scale,96*scale,PixelFormats.Pbgra32);
     bitmap.Render(pill);
     var png=new PngBitmapEncoder();png.Frames.Add(BitmapFrame.Create(bitmap));
     using(var file=File.Create(Path.Combine(folder,"HUD-silence-"+pct+".png")))png.Save(file);
     if(i==1){
       ShowHud(true);
       if(notice||bars.Count==0)throw new Exception("HUD replacement");
       CloseHud();
     }else{
       shown=DateTime.UtcNow.AddSeconds(-3.1);UpdateHud();
       if(hud!=null)throw new Exception("HUD timeout");
     }
   }
   cfg.Size=saved;
   Console.WriteLine("PASS silent recording HUD, replacement and timeout");
 }
}
