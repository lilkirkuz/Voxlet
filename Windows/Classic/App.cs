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

[assembly:System.Reflection.AssemblyVersion("0.3.0.0")]
[assembly:System.Reflection.AssemblyFileVersion("0.3.0.0")]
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
   for(int i=0;i<n;i++)bars.Add(Box(pill,27+i*(pillIndex==0?4.5:pillIndex==1?4.4:5.3),h/2-1,2.5,3,i<n/2?"42F1EF":"32BFFF",1.25));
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
   Title="Voxlet · Windows 0.3";FontFamily=new FontFamily("Segoe UI");FontSize=13;
   WindowStartupLocation=WindowStartupLocation.CenterScreen;
   TextOptions.SetTextFormattingMode(frame,TextFormattingMode.Ideal);
   frame.Width=900;frame.Height=690;frame.ClipToBounds=true;
   InitLayout();
   Background=B("2D2D2D");Loaded+=delegate{Setup();};
   AllowDrop=true;Drop+=(o,e)=>{var files=e.Data.GetData(DataFormats.FileDrop) as string[];if(files!=null&&files.Length==1)Import(page==2,files[0]);};
 }
 static void Capture(FrameworkElement c,string name,int pct){
   c.UpdateLayout();
   double f=pct/100.0;
   int w=(int)Math.Ceiling(c.ActualWidth*f),h=(int)Math.Ceiling(c.ActualHeight*f);
   var img=new RenderTargetBitmap(w,h,96*f,96*f,PixelFormats.Pbgra32);
   img.Render(c);var encoder=new PngBitmapEncoder();encoder.Frames.Add(BitmapFrame.Create(img));
   using(var fstream=File.Create(name+".png"))encoder.Save(fstream);
   img.Clear();
 }
 void Test(string wav,string folder){
   Directory.CreateDirectory(folder);
   Console.WriteLine("Silent QA, no devices, bindings, clipboard or persistent history");
   var sw=Stopwatch.StartNew();
   var e=Decode(Recorder.Wave(wav),true,"Проверка записи");sw.Stop();
   if(!e.Text.Contains("Сегодня хорошая погода")||!e.Timed.StartsWith("00:"))throw new Exception("ASR failed");
   Console.WriteLine("ASR "+sw.ElapsedMilliseconds+" ms "+e.Text+" | "+e.Timed);
   try{Decode(new byte[64000],false,"");throw new Exception("Silence failed");}catch(Exception ex){if(ex.Message!="Речь не обнаружена.")throw;}
   cfg.Rules.Add(new Rule{From="вокслет",To="Voxlet"});cfg.Rules.Add(new Rule{From="тайни аср",To="TinyASR"});
   if(Transform("Вокслет",0)!="Voxlet"||Transform("Проверка.",1)!="проверка"||Transform("Раз. Два",2)!="• Раз\n• Два")throw new Exception("Rules");
   var d=Decode(Recorder.Wave(wav),false,"Микрофон");Accept(d);
   var raw=Recorder.Wave(wav);
   var sample=new MemoryStream();
   for(int k=0;k<3;k++){sample.Write(raw,0,raw.Length);sample.Write(new byte[64000],0,64000);}
   var longEntry=Decode(sample.ToArray(),true,"Проверка таймкодов");
   Console.WriteLine(longEntry.Timed);
   if(longEntry.Timed.Split('\n').Length<3)throw new Exception("Timestamps");
   Accept(e);Accept(longEntry);
   var scales=new[]{100,125,150};
   int shots=0;
   var sizesToTest=new[]{new Size(780,520),new Size(900,690),new Size(1280,880)};
   foreach(var theme in new[]{2,1}){
     cfg.Theme=theme;
     foreach(var size in sizesToTest){
       Width=size.Width;Height=size.Height;UpdateLayout();
       Reflow(size.Width,size.Height);
       client.Measure(size);client.Arrange(new Rect(size));client.UpdateLayout();
       if(Math.Abs(client.ActualWidth-size.Width)>1||Math.Abs(client.ActualHeight-size.Height)>1)throw new Exception("Client area "+client.RenderSize);
       string prefix=(theme==2?"dark":"light")+"-"+(int)size.Width+"x"+(int)size.Height;
       Action<string> shot=s=>{
         client.UpdateLayout();
         if(Math.Abs(frame.RenderTransform.Value.M11*frame.Width-size.Width)>1 || Math.Abs(frame.RenderTransform.Value.M22*frame.Height-size.Height)>1)throw new Exception("Layout "+prefix);
         if(scroll.ScrollableWidth>1)throw new Exception("Width "+s);
         foreach(int pct in scales){
           string sub=Path.Combine(folder,prefix+"-"+pct);Directory.CreateDirectory(sub);
           Capture(client,Path.Combine(sub,s),pct);shots++;
         }
       };
       for(int i=0;i<7;i++){
         Navigate(i);shot((i+1).ToString("00")+"-"+names[i]);
         if(i==2){
           timed=false;Draw(true);shot("03-plain");timed=true;
           var entries=cfg.History;var selectedItem=selected;
           cfg.History=new List<Entry>();selected=null;Draw(true);shot("03-empty");
           cfg.History=entries;selected=selectedItem;
         }
         if(i==5){
           scroll.ScrollToBottom();client.UpdateLayout();
           if(scroll.ScrollableHeight-scroll.VerticalOffset>1)throw new Exception("Bottom unreachable");
           shot("06-bottom");
         }
       }
       Console.WriteLine(prefix+" 100/125/150 PASS");
     }
   }
   for(int i=0;i<3;i++){cfg.Size=i;ShowHud(true);foreach(int pct in scales){Capture(pill,Path.Combine(folder,"HUD-"+i+"-"+pct),pct);shots++;}CloseHud();}
   Console.WriteLine("PNG count "+shots);
   using(var xml=new MemoryStream()){
     serializer.Serialize(xml,cfg);xml.Position=0;
     var read=(Prefs)serializer.Deserialize(xml);
     if(read.History.Count!=3||read.History[0].Timed!=longEntry.Timed||read.Rules.Count!=2)throw new Exception("History serialization");
   }
   Console.WriteLine("PASS pages=7 HUD=3 rules=3 silence=empty history=3");
 }
 [STAThread] public static int Run(string[] args){
   testing=args.Length==3&&args[0]=="--test";
   try{
     using(var mutex=new Mutex(true,testing?Guid.NewGuid().ToString():@"Local\VoxletWindows03Compat")){
       if(!mutex.WaitOne(0)){MessageBox.Show("Voxlet уже запущен. Откройте его из области уведомлений.");return 1;}
       AppContext.SetSwitch("Switch.System.Windows.DoNotScaleForDpiChanges",false);var app=new Application{ShutdownMode=ShutdownMode.OnMainWindowClose};var window=new Main();
       if(testing){window.Show();window.Test(args[1],args[2]);window.Close();return 0;}
       return app.Run(window);
     }
   }catch(Exception ex){if(testing)Console.Error.WriteLine(ex);else MessageBox.Show(ex.Message,"Voxlet");return 1;}
 }
}
class Program{[STAThread]static int Main(string[] args){return global::Main.Run(args);}}
