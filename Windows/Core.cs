using System;
using System.Collections.Generic;
using System.Linq;
using System.IO;
using System.Text;
using System.Text.RegularExpressions;
using System.Xml.Serialization;
using System.Diagnostics;
using System.Globalization;
using System.Windows;
using System.Windows.Threading;
using System.Windows.Interop;
using System.Windows.Input;
using System.Threading.Tasks;
using System.Runtime.InteropServices;
using Microsoft.Win32;

public class Rule {public string From,To;}
public class Entry {
 public string Title,Text,Timed,Audio;
 public double Duration;
 public DateTime Date=DateTime.Now;
 public bool Meeting;
 public string Stamp{get{return Date.ToString("d MMM yyyy г.  HH:mm",CultureInfo.GetCultureInfo("ru-RU"));}}
}
public class Prefs {
 public int Source=1;
 public bool KeepMic,KeepMeet;
 public int Style,Size=1,Theme=2,Key=86,Mods=3;
 public bool Hide,Hold,Background,CopyOnly=true,F5;
 public List<Rule> Rules=new List<Rule>();
 public List<Entry> History=new List<Entry>();
}
partial class Main:Window {
 static string root=AppDomain.CurrentDomain.BaseDirectory;
 static string dir=Path.Combine(root,"Data"),file=Path.Combine(dir,"Voxlet.xml");
 static bool testing;
 static XmlSerializer serializer=new XmlSerializer(typeof(Prefs));
 Prefs cfg=new Prefs();
 string draft="";
 Entry selected;
 bool busy,meeting,latched,picking;
 IntPtr handle,destination;
 Capture mic;
 DispatcherTimer timer=new DispatcherTimer{Interval=TimeSpan.FromMilliseconds(55)};
 System.Windows.Forms.NotifyIcon tray;
 [DllImport("user32.dll")] static extern bool RegisterHotKey(IntPtr h,int id,uint mod,uint key);
 [DllImport("user32.dll")] static extern bool UnregisterHotKey(IntPtr h,int id);
 [DllImport("user32.dll")] static extern short GetAsyncKeyState(int key);
 [DllImport("user32.dll")] static extern IntPtr GetForegroundWindow();
 [DllImport("user32.dll")] static extern void keybd_event(byte vk,byte scan,uint flags,UIntPtr extra);
 string Shortcut{get{return ((cfg.Mods&2)>0?"Ctrl + ":"")+((cfg.Mods&1)>0?"Alt + ":"")+((cfg.Mods&4)>0?"Shift + ":"")+KeyInterop.KeyFromVirtualKey(cfg.Key);}}
 static string Clock(double sec){return ((int)sec/60).ToString("00")+":"+((int)sec%60).ToString("00");}
 void Save(){
   if(testing)return;
   try{
    Directory.CreateDirectory(dir);
    using(var s=File.Create(file+".tmp"))serializer.Serialize(s,cfg);
    if(File.Exists(file))File.Replace(file+".tmp",file,null);else File.Move(file+".tmp",file);
   }catch(Exception e){MessageBox.Show("Не удалось сохранить настройки и историю. "+e.Message);}
 }
 string Transform(string s,int style){
   foreach(var r in cfg.Rules)s=Regex.Replace(s,@"(?<![\p{L}\p{N}])"+Regex.Escape(r.From)+@"(?![\p{L}\p{N}])",m=>r.To,RegexOptions.IgnoreCase);
   return style==1?s.ToLowerInvariant().Trim('.'):style==2?"• "+s.Replace(". ","\n• "):s;
 }
 Entry Decode(byte[] audio,bool meet,string name){
   if(audio.Length<3200)throw new Exception("Слишком короткая запись.");
   var si=new ProcessStartInfo(Path.Combine(root,@"bin\voxlet-asr.exe")){UseShellExecute=false,CreateNoWindow=true,RedirectStandardInput=true,RedirectStandardOutput=true,StandardOutputEncoding=Encoding.UTF8};
   var words=new List<string>();var times=new List<double>();var ends=new List<double>();
   using(var p=Process.Start(si)){
     using(var input=p.StandardInput.BaseStream)input.Write(audio,0,audio.Length);
     string line;
     while((line=p.StandardOutput.ReadLine())!=null){
       var a=line.Split('\t');if(a.Length<3)continue;
       times.Add(double.Parse(a[0],CultureInfo.InvariantCulture));ends.Add(double.Parse(a[1],CultureInfo.InvariantCulture));words.Add(a[2]);
     }
     p.WaitForExit();if(p.ExitCode!=0)throw new Exception("Ошибка TinyASR. Проверьте папку Assets.");
   }
   if(words.Count==0)throw new Exception("Речь не обнаружена.");
   int start=0;var lines=new List<string>();
   for(int i=0;i<words.Count;i++){
     if(i==words.Count-1||i-start>=37|| (i-start>=8 && Regex.IsMatch(words[i],@"[.?!…]$"))||times[i+1]-ends[i]>1.3){
       lines.Add(Clock(times[start])+"\t"+string.Join(" ",words.Skip(start).Take(i-start+1)));start=i+1;
     }
   }
   return new Entry{Title=name,Text=string.Join(" ",words),Timed=string.Join("\n",lines),Meeting=meet,Duration=audio.Length/32000.0};
 }
 void Accept(Entry e){
   e.Text=Transform(e.Text,e.Meeting?0:cfg.Style);
   e.Timed=string.Join("\n",e.Timed.Split('\n').Select(l=>l.Substring(0,l.IndexOf('\t')+1)+Transform(l.Substring(l.IndexOf('\t')+1),0)));
   if(!cfg.Hide){cfg.History.Insert(0,e);Save();}
   if(e.Meeting){selected=e;page=2;}
   else {draft=e.Text;page=0;}

 }
 bool Copy(string t){
   if(testing||string.IsNullOrEmpty(t))return false;
   try{Clipboard.SetText(t);return true;}catch{MessageBox.Show("Буфер обмена занят.");return false;}
 }
 bool Deliver(string text,IntPtr target){
   if(!Copy(text))return false;
   if(cfg.CopyOnly||target==IntPtr.Zero||target!=GetForegroundWindow()||Keyboard.Modifiers!=ModifierKeys.None)return false;
   keybd_event(17,0,0,UIntPtr.Zero);keybd_event(86,0,0,UIntPtr.Zero);keybd_event(86,0,2,UIntPtr.Zero);keybd_event(17,0,2,UIntPtr.Zero);return true;
 }
 async void ProcessAudio(byte[] data,bool meet,string path,IntPtr target){
   bool keep=!cfg.Hide&&(meet?cfg.KeepMeet:cfg.KeepMic);
   StopPlay();busy=true;Draw();
   try{
     if(data==null)data=await Task.Run(()=>ImportPcm(path));
     var e=await Task.Run(()=>Decode(data,meet,path!=null?Path.GetFileNameWithoutExtension(path):meet?"Встреча "+DateTime.Now.ToString("dd.MM HH:mm"):"Микрофон"));
     if(keep&&!cfg.Hide&&(meet?cfg.KeepMeet:cfg.KeepMic)){
       try{StoreAudio(e,data);}catch(Exception ex){MessageBox.Show("Аудио не сохранено. "+ex.Message);}
     }
     Accept(e);
     if(!meet && target!=IntPtr.Zero && target!=handle)Deliver(e.Text,target);
   }catch(Exception ex){MessageBox.Show(ex.Message,"Voxlet");}
   finally{busy=false;Draw();}
 }
 void Import(bool meet,string path=null){
   if(testing||mic!=null||busy)return;
   if(path==null){var d=new OpenFileDialog{Filter="Аудио и видео|*.wav;*.mp3;*.mp4;*.m4a;*.mov;*.mkv;*.wmv;*.avi;*.wma;*.aac;*.flac;*.webm|Все файлы|*.*"};if(d.ShowDialog(this)!=true)return;path=d.FileName;}
   ProcessAudio(null,meet,path,IntPtr.Zero);
 }
 void Toggle(bool meet=false,bool external=false,int key=0){
   if(testing||busy||picking)return;
   if(mic!=null){Finish(false);return;}
   try{
     destination=external?GetForegroundWindow():IntPtr.Zero;
     StopPlay();mic=new Capture(meet?cfg.Source:1);meeting=meet;latched=external&&cfg.Hold;heldKey=key;
     ShowHud(false);Draw();
   }catch(Exception e){if(mic!=null)mic.Dispose();mic=null;MessageBox.Show(e.Message,"Voxlet");}
 }
 int heldKey;
 void Finish(bool cancel){
   if(mic==null)return;
   latched=false;
   var r=mic;mic=null;CloseHud();
   try{using(r){if(!cancel)ProcessAudio(r.Stop(),meeting,null,destination);}}
   catch(Exception e){MessageBox.Show(e.Message);}
   Draw();
 }

 void Tick(){
   PlaybackTick();
   if(mic!=null){
     try{mic.Read();if((latched && GetAsyncKeyState(heldKey)>=0)||mic.Seconds>=7200){Finish(false);return;}}
     catch(Exception ex){Finish(true);MessageBox.Show(ex.Message);return;}

   }
   UpdateHud();Pulse();
 }
 bool bound;
 void Bind(){
   if(testing)return;
   UnregisterHotKey(handle,1);UnregisterHotKey(handle,2);
   bound=RegisterHotKey(handle,1,(uint)(cfg.Mods|0x4000),(uint)cfg.Key);
   if(cfg.F5&&!RegisterHotKey(handle,2,0x4000,116)){cfg.F5=false;MessageBox.Show("F5 уже занята.");}
 }
 IntPtr Hook(IntPtr h,int msg,IntPtr w,IntPtr l,ref bool handled){
   if(msg==0x312){handled=true;Toggle(false,true,w.ToInt32()==2?116:cfg.Key);}
   return IntPtr.Zero;
 }
 void OnKey(object sender,KeyEventArgs e){
   if(!picking)return;e.Handled=true;
   var k=e.Key==Key.System?e.SystemKey:e.Key;
   if(k==Key.Escape){picking=false;Bind();Draw();return;}
   int vk=KeyInterop.VirtualKeyFromKey(k);
   int mods=(int)Keyboard.Modifiers;
   if((vk<48||vk>90)&&(vk<112||vk>135))return;
   if((mods&7)==0&&vk<112)return;
   if(vk==116 && mods==0)cfg.F5=false;
   cfg.Key=vk;cfg.Mods=mods&7;picking=false;Bind();Save();Draw();
 }
 void Reveal(){Show();WindowState=WindowState.Normal;Activate();}
 void Setup(){
   if(testing){bound=true;Draw();return;}
   handle=new WindowInteropHelper(this).Handle;HwndSource.FromHwnd(handle).AddHook(Hook);
   Bind();PreviewKeyDown+=OnKey;timer.Tick+=delegate{Tick();};timer.Start();
   if(!testing){
     tray=new System.Windows.Forms.NotifyIcon{Text="Voxlet",Icon=System.Drawing.Icon.ExtractAssociatedIcon(System.Reflection.Assembly.GetExecutingAssembly().Location),Visible=true};
     tray.DoubleClick+=delegate{Reveal();};
     var menu=new System.Windows.Forms.ContextMenu();
     menu.MenuItems.Add("Открыть Voxlet",delegate{Reveal();});
     menu.MenuItems.Add("Записать / остановить",delegate{Toggle();});
     menu.MenuItems.Add("Завершить Voxlet",delegate{Close();});tray.ContextMenu=menu;
     if(cfg.Background)Hide();
   }
   Draw();
 }
 protected override void OnClosing(System.ComponentModel.CancelEventArgs e){
   if(testing){CloseHud();ready=false;view.Dispose();base.OnClosing(e);return;}
   if(busy){e.Cancel=true;return;}
   if(mic!=null && MessageBox.Show("Отменить запись и выйти?","Voxlet",MessageBoxButton.YesNo)!=MessageBoxResult.Yes){e.Cancel=true;return;}
   ready=false;view.Dispose();timer.Stop();StopPlay();CloseHud();if(mic!=null)mic.Dispose();if(tray!=null)tray.Dispose();
   UnregisterHotKey(handle,1);UnregisterHotKey(handle,2);base.OnClosing(e);
 }
}
