using System;
using System.Windows;
using System.Windows.Media;
using System.Windows.Media.Imaging;
using System.IO;
using System.Threading.Tasks;
using System.Linq;
using System.Diagnostics;
using Microsoft.Web.WebView2.Core;
partial class Main{
 int shotCount;
 async Task Check(bool ok,string message){
   if(!ok)throw new Exception(message);
   await Task.Delay(1);
 }
 async Task Snap(string folder,string name){
   var core=view.CoreWebView2;await Task.Delay(120);
   var status=await core.ExecuteScriptAsync(@"(()=>{const m=document.querySelector('main'),a=document.querySelector('aside');
     let o=[...document.querySelectorAll('button,h1,input:not([type=range]),select')].filter(x=>x.tagName!='INPUT'&&x.scrollWidth>x.clientWidth+2).map(x=>x.textContent);
     if(m.scrollWidth>m.clientWidth+1||a.scrollWidth>a.clientWidth+1)o.push('layout');
     return [innerWidth,innerHeight,devicePixelRatio,document.querySelector('h1')?.innerText,o.join('|')];})()");
   var result=js.Deserialize<object[]>(status);
   if(result[3]==null||result[4].ToString()!="")throw new Exception("Layout "+folder+" "+name+" "+status);
   if(name=="01-home")Console.WriteLine(Path.GetFileName(folder)+" "+status);
   var resultPng=await core.CallDevToolsProtocolMethodAsync("Page.captureScreenshot","{\"format\":\"png\",\"captureBeyondViewport\":true,\"fromSurface\":true,\"optimizeForSpeed\":true}");
   byte[] bytes=Convert.FromBase64String(js.Deserialize<System.Collections.Generic.Dictionary<string,string>>(resultPng)["data"]);
   using(var memory=new MemoryStream(bytes)){
     var png=new PngBitmapDecoder(memory,BitmapCreateOptions.PreservePixelFormat,BitmapCacheOption.OnLoad);
     var img=png.Frames[0];int w=(int)Math.Ceiling(Convert.ToDouble(result[0])*Convert.ToDouble(result[2])),h=(int)Math.Ceiling(Convert.ToDouble(result[1])*Convert.ToDouble(result[2]));
     if(Math.Abs(img.PixelWidth-w)>1||Math.Abs(img.PixelHeight-h)>1)throw new Exception("Pixel dimensions "+img.PixelWidth+"x"+img.PixelHeight+" vs "+w+"x"+h);
     var encoder=new PngBitmapEncoder();encoder.Frames.Add(img);
     using(var f=File.Create(Path.Combine(folder,name+".png")))encoder.Save(f);
   }
   shotCount++;
 }
 void HudTest(string folder){
   for(int i=0;i<3;i++){
     cfg.Size=i;ShowHud(true);pill.UpdateLayout();
     foreach(int pct in new[]{100,125,150}){
       double ratio=pct/100.0;var bitmap=new RenderTargetBitmap((int)Math.Ceiling(pill.Width*ratio),(int)Math.Ceiling(pill.Height*ratio),96*ratio,96*ratio,PixelFormats.Pbgra32);
       bitmap.Render(pill);var png=new PngBitmapEncoder();png.Frames.Add(BitmapFrame.Create(bitmap));
       using(var f=File.Create(Path.Combine(folder,"HUD-"+i+"-"+pct+".png")))png.Save(f);shotCount++;
     }
     CloseHud();
   }
 }
 async Task Go(int target){
   var core=view.CoreWebView2;
   await core.ExecuteScriptAsync("document.querySelector('[data-page=\""+target+"\"]').click()");
   for(int n=0;page!=target&&n<50;n++)await Task.Delay(20);
   if(page!=target)throw new Exception("Navigation "+target);
 }
 async void TestStudio(){
   try{
     var folder=Path.GetFullPath(testArgs[2]);Directory.CreateDirectory(folder);
     var core=view.CoreWebView2;
     await Task.Delay(600);Console.WriteLine("Silent test, isolated state");
     TestUpdatePanel(folder);shotCount++;CheckShortcutLogic();
     await Go(5);await Task.Delay(180);
     foreach(var key in new[]{"ControlRight","ControlLeft","KeyV","Escape"}){
       await core.ExecuteScriptAsync("document.querySelector('[data-op=hotkey]').click()");
       await Task.Delay(170);
       await Check(picking,"Picker did not start");
       string code=key=="KeyV"?"ControlRight":key;
       string events="function hit(type,code,ctrl,alt){document.dispatchEvent(new KeyboardEvent(type,{code:code,key:code,ctrlKey:ctrl,altKey:alt,bubbles:true,cancelable:true}))}";
       await core.ExecuteScriptAsync("(()=>{"+events+"hit('keydown','"+code+"',true,false);"+
          (key=="KeyV"?"hit('keydown','KeyV',true,true);":"")+"hit('keyup','"+code+"',false,false);})()");
       for(int wait=0;wait<60;wait++){
         if(!picking&&await core.ExecuteScriptAsync("!dialog.open")=="true")break;
         await Task.Delay(40);
       }
       int expected=key=="ControlRight"?163:key=="ControlLeft"?162:86;
       await Check(!picking&&cfg.Key==expected&&cfg.Mods==(expected==86?3:0)&&await core.ExecuteScriptAsync("!dialog.open")=="true","Picker "+key);
       Console.WriteLine("PASS dialog closed "+key+" "+Shortcut);
     }
     await Go(0);await Task.Delay(200);
     var raw=Recorder.Wave(testArgs[1]);var sw=Stopwatch.StartNew();
     var d=await Task.Run(()=>Decode(raw,false,"Синтетическая речь"));sw.Stop();
     Console.WriteLine("ASR "+sw.ElapsedMilliseconds+"ms "+d.Text);
     if(!d.Text.Contains("Сегодня хорошая погода"))throw new Exception("ASR mismatch");
     await Snap(folder,"00-empty");
     var sample=new MemoryStream();
     for(int i=0;i<3;i++){sample.Write(raw,0,raw.Length);sample.Write(new byte[64000],0,64000);}
     var e=await Task.Run(()=>Decode(sample.ToArray(),true,"Проверка таймкодов"));
     Console.WriteLine(e.Timed);
     if(e.Timed.Split('\n').Length!=3)throw new Exception("timestamps");
     var silence=await Task.Run(()=>Decode(new byte[64000],false,""));
     TestNotice(silence,folder);shotCount+=3;
     Accept(e);Accept(d);draft="";
     cfg.Rules.Add(new Rule{From="вокслет",To="Voxlet"});cfg.Rules.Add(new Rule{From="тайни аср",To="TinyASR"});
     if(Transform("Вокслет",0)!="Voxlet"||Transform("Тест.",1)!="тест"||Transform("Раз. Два",2)!="• Раз\n• Два")throw new Exception("Rules");
     Draw();await Task.Delay(260);
     await core.ExecuteScriptAsync("document.querySelector('[data-op=format]').click();dialog.querySelector('[data-op=Style][data-i=\"1\"]').click()");
     await Task.Delay(240);await Check(cfg.Style==1,"Style");
     cfg.Style=0;Draw();await Go(3);await Task.Delay(120);
     await core.ExecuteScriptAsync("document.querySelector('#from').value='тест';document.querySelector('#to').value='ТЕСТ';document.querySelector('#rule').requestSubmit()");
     await Task.Delay(200);await Check(cfg.Rules.Count==3,"Add rule");
     await core.ExecuteScriptAsync("document.querySelector('[data-op=remove][data-i=\"2\"]').click()");
     await Task.Delay(200);await Check(cfg.Rules.Count==2,"Remove rule");
     await Go(1);await Task.Delay(140);
     await Check(await core.ExecuteScriptAsync("(()=>{let s=document.querySelector('#search');s.value='таймкодов';s.dispatchEvent(new Event('input',{bubbles:true}));return document.querySelectorAll('.entry').length})()")=="1","Search");
     await Go(0);
     var sizes=new[]{new Size(780,520),new Size(1120,770),new Size(1280,880)};
     foreach(var size in sizes)foreach(int pct in new[]{100,125,150}){
       double factor=pct/100.0;
       double dpi=VisualTreeHelper.GetDpi(this).DpiScaleX;
       Width=Math.Ceiling(size.Width*factor)/dpi;Height=Math.Ceiling(size.Height*factor)/dpi;UpdateLayout();
       await core.CallDevToolsProtocolMethodAsync("Emulation.setDeviceMetricsOverride",js.Serialize(new{width=(int)size.Width,height=(int)size.Height,deviceScaleFactor=factor,mobile=false}));
       await Task.Delay(200);
       foreach(int theme in new[]{2,1}){
         cfg.Theme=theme;Draw();await Task.Delay(50);
         var sub=Path.Combine(folder,(theme==2?"dark":"light")+"-"+(int)size.Width+"x"+(int)size.Height+"-"+pct);
         Directory.CreateDirectory(sub);
         string[] pages={"01-home","02-history","03-meeting","04-dictionary","05-help","06-settings","07-release"};
         for(int i=0;i<7;i++){
           await Go(i);await Snap(sub,pages[i]);
           if(i==2){
             await core.ExecuteScriptAsync("document.querySelector('.entry').click()");
             await Snap(sub,"03-detail");
             await Check(await core.ExecuteScriptAsync("document.querySelector('dialog').innerText.includes('погода')")=="true","Text");
             await core.ExecuteScriptAsync("dialog.close()");
           }
           if(i==5){
             await core.ExecuteScriptAsync("document.querySelector('main').scrollTop=99999");
             await Snap(sub,"06-bottom");
             await Check(await core.ExecuteScriptAsync("document.querySelector('[data-op=folder]').getBoundingClientRect().bottom<=innerHeight")=="true","Settings bottom");
           }
         }
       }
     }
     HudTest(folder);Console.WriteLine("PASS "+shotCount+" screenshots");Close();
   }catch(Exception ex){Fail(ex);}
 }
}
