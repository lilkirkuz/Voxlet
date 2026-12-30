using System;
using System.Windows;
using System.Windows.Controls;
using System.Windows.Media;
using System.Windows.Media.Imaging;
using System.Windows.Threading;
using System.Diagnostics;
using System.IO;
using System.Linq;
using System.Collections.Generic;
using System.Threading;
using System.Runtime.InteropServices;

[assembly:System.Reflection.AssemblyVersion("0.5.0.0")]
[assembly:System.Reflection.AssemblyFileVersion("0.5.0.0")]
partial class Main{
 Window hud;
 Canvas pill;
 TextBlock hudTime;
 DateTime shown;
 int pillIndex;
 List<Border> bars=new List<Border>();
 double[] levels=new double[24];
 void CloseHud(){if(hud!=null){hud.Close();hud=null;}bars.Clear();hudTime=null;}
 void ShowHud(bool preview){
   CloseHud();pillIndex=cfg.Size;
   int w=new[]{104,160,222}[pillIndex],h=new[]{26,32,40}[pillIndex],n=new[]{11,14,24}[pillIndex];
   var area=SystemParameters.WorkArea;
   pill=new Canvas{Width=w,Height=h,Background=Brushes.Transparent};
   hud=new Window{WindowStyle=WindowStyle.None,ResizeMode=ResizeMode.NoResize,AllowsTransparency=true,Background=Brushes.Transparent,Topmost=true,ShowActivated=false,ShowInTaskbar=false,Width=w,Height=h,Left=area.Left+(area.Width-w)/2,Top=area.Top+9,Content=pill};
   Box(pill,0,0,w,h,"000000",h/2);
   L(pill,"×",3,0,21,h,16,false,"BBBBBB",true);
   Hit(pill,0,0,24,h,()=>{if(preview)CloseHud();else Finish(true);},"Отменить",14);
   Box(pill,w-24,h/2-9,18,18,"451516",9);Box(pill,w-19,h/2-4,8,8,"FF453A",2);
   Hit(pill,w-27,0,27,h,()=>{if(preview)CloseHud();else Finish(false);},"Завершить",12);
   if(pillIndex!=0)hudTime=L(pill,"00:00",w-70,0,42,h,12,true,"EEEEEE",true);
   for(int i=0;i<n;i++)bars.Add(Box(pill,27+i*(pillIndex==0?4.5:pillIndex==1?4.4:5.3),h/2-1,2.5,3,i<n/2?"8D8AFF":"C397FF",1.25));
   shown=DateTime.UtcNow;Array.Clear(levels,0,24);if(testing){hud.Left=-12000;hud.Top=-12000;hud.Topmost=false;}hud.Show();UpdateHud();
 }
 void UpdateHud(){
   if(hud==null)return;
   double time=(DateTime.UtcNow-shown).TotalSeconds;
   if(mic==null&&time>4){CloseHud();return;}
   Array.Copy(levels,1,levels,0,23);levels[23]=mic==null?0:Math.Min(1,Math.Sqrt(mic.Level)*1.9);
   for(int i=0;i<bars.Count;i++){
     double v=mic==null?Math.Abs(Math.Sin(time*5+i*2.4)):levels[24-bars.Count+i];
     double h=Math.Max(2.5,v*hud.Height*.79*(.52+.48*Math.Sin((i+1)*Math.PI/(bars.Count+1))));
     bars[i].Height=h;Canvas.SetTop(bars[i],(hud.Height-h)/2);
   }
   if(hudTime!=null)hudTime.Text=mic==null?Clock(time):mic.paused?"Ⅱ":Clock(mic.Seconds);
 }
 Main(){
   if(!testing&&File.Exists(file))using(var f=File.OpenRead(file))cfg=(Prefs)serializer.Deserialize(f);
   Title="Voxlet";FontFamily=new FontFamily("Segoe UI");FontSize=13;
   WindowStartupLocation=WindowStartupLocation.CenterScreen;
   CreateStudio();
 }
 [STAThread] public static int Run(string[] args){

   testing=args.Length==3&&args[0]=="--test";
   try{
     using(var mutex=new Mutex(true,testing?Guid.NewGuid().ToString():@"Local\VoxletWindows05")){
       if(!mutex.WaitOne(0)){MessageBox.Show("Voxlet уже запущен. Откройте его из области уведомлений.");return 1;}
       AppContext.SetSwitch("Switch.System.Windows.DoNotScaleForDpiChanges",false);var app=new Application{ShutdownMode=ShutdownMode.OnMainWindowClose};var window=new Main();
       if(testing){window.testArgs=args;window.WindowStartupLocation=WindowStartupLocation.Manual;window.Left=-12000;window.Top=-12000;window.ShowActivated=false;window.ShowInTaskbar=false;}
       return app.Run(window);
     }
   }catch(Exception ex){if(testing)Console.Error.WriteLine(ex);else MessageBox.Show(ex.Message,"Voxlet");return 1;}
 }
}
class Program{[STAThread]static int Main(string[] args){return global::Main.Run(args);}}
