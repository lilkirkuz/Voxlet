using System;
using System.Windows;
using System.Windows.Shell;
using System.Windows.Media;
using System.Linq;
using System.Collections.Generic;
using System.IO;
using System.Diagnostics;
using Microsoft.Web.WebView2.Core;
using Microsoft.Web.WebView2.Wpf;
using System.Web.Script.Serialization;
using System.Threading.Tasks;
using Microsoft.Win32;
partial class Main{
 WebView2 view;
 bool ready;
 string[] testArgs;
 const string origin="https://voxlet.example/index.html";
 JavaScriptSerializer js=new JavaScriptSerializer{MaxJsonLength=int.MaxValue};
 List<Entry> entries=new List<Entry>();
 void CreateStudio(){
   var area=SystemParameters.WorkArea;
   Width=Math.Min(1120,area.Width-26);Height=Math.Min(770,area.Height-28);
   MinWidth=Math.Min(760,Width);MinHeight=Math.Min(510,Height);
   Background=B("101014");
   WindowChrome.SetWindowChrome(this,new WindowChrome{CaptionHeight=0,ResizeBorderThickness=new Thickness(6),GlassFrameThickness=new Thickness(0),UseAeroCaptionButtons=false});
   view=new WebView2{DefaultBackgroundColor=System.Drawing.Color.FromArgb(16,16,20)};
   Content=view;Loaded+=async delegate{
     try{
       string cache=testing?Path.Combine(Path.GetDirectoryName(Path.GetFullPath(testArgs[2])),".qa-"+Guid.NewGuid().ToString("N")):Path.Combine(root,"WebCache");
       var options=testing?new CoreWebView2EnvironmentOptions("--disable-backgrounding-occluded-windows --disable-background-timer-throttling --disable-renderer-backgrounding"):null;
       var env=await CoreWebView2Environment.CreateAsync(null,cache,options);
       if(testing)view.DefaultBackgroundColor=System.Drawing.Color.FromArgb(16,16,20);
       await view.EnsureCoreWebView2Async(env);var core=view.CoreWebView2;
       if(testing)core.IsMuted=true;
       core.Settings.IsNonClientRegionSupportEnabled=true;
       core.Settings.AreDefaultContextMenusEnabled=false;core.Settings.IsZoomControlEnabled=false;
       core.Settings.AreDevToolsEnabled=false;core.Settings.AreBrowserAcceleratorKeysEnabled=false;
       core.Settings.IsStatusBarEnabled=false;core.Settings.IsPasswordAutosaveEnabled=false;
       core.Settings.IsGeneralAutofillEnabled=false;core.Settings.AreHostObjectsAllowed=false;
       core.SetVirtualHostNameToFolderMapping("voxlet.example",Path.Combine(root,"web"),CoreWebView2HostResourceAccessKind.Deny);
       core.NavigationStarting+=(s,e)=>{e.Cancel=e.Uri!=origin;};
       core.NewWindowRequested+=(s,e)=>{e.Handled=true;};
       core.PermissionRequested+=(s,e)=>{e.State=CoreWebView2PermissionState.Deny;};
       core.WebMessageReceived+=(s,e)=>{
          if(e.Source!=origin)return;
          var payload=e.WebMessageAsJson;
          string path=null;
          if(e.AdditionalObjects!=null&&e.AdditionalObjects.Count==1){
            var f=e.AdditionalObjects[0] as CoreWebView2File;if(f!=null)path=f.Path;
          }
          Dispatcher.BeginInvoke(new Action(()=>{try{Command(js.Deserialize<Cmd>(payload),path);}catch(Exception ex){Fail(ex);}}));
       };
       core.NavigationCompleted+=(s,e)=>{if(!e.IsSuccess)Fail(new Exception(e.WebErrorStatus.ToString()));};
       Setup();core.Navigate(origin);
     }catch(Exception ex){Fail(ex);if(!testing)Close();}
   };
 }
 void Fail(Exception ex){
   if(testing){Console.Error.WriteLine(ex);Application.Current.Shutdown(1);}
   else MessageBox.Show(ex.Message,"Voxlet");
 }
 void PickResult(bool success){Send(new {keyResult=true,success,error=keyError,shortcut=Shortcut});}
 void Send(object obj){if(ready&&view.CoreWebView2!=null)view.CoreWebView2.PostWebMessageAsJson(js.Serialize(obj));}
 void Draw(bool first=false){
   if(!ready)return;
   entries=cfg.History.ToList();
   if(selected!=null&&!entries.Contains(selected))entries.Insert(0,selected);
   bool light=cfg.Theme==1||cfg.Theme==0&&Convert.ToInt32(Registry.GetValue(@"HKEY_CURRENT_USER\Software\Microsoft\Windows\CurrentVersion\Themes\Personalize","AppsUseLightTheme",0))==1;
   Send(new {testing,page,busy,live=mic!=null,paused=mic!=null&&mic.paused,meeting,light,draft,shortcut=Shortcut,bound,
     cfg.Style,cfg.Size,cfg.Theme,cfg.Source,cfg.KeepMic,cfg.KeepMeet,cfg.Hide,cfg.Background,cfg.Hold,cfg.CopyOnly,cfg.F5,cfg.Rules,
     selected=entries.IndexOf(selected),playing=entries.IndexOf(playing),
     entries=entries.Select((e,i)=>new{i,e.Title,e.Text,e.Timed,e.Meeting,e.Stamp,length=Clock(e.Duration),seconds=e.Duration,audio=HasAudio(e),day=e.Date.Date==DateTime.Today?"Сегодня":e.Date.Date==DateTime.Today.AddDays(-1)?"Вчера":e.Date.ToString("dd.MM.yyyy"),time=e.Date.ToString("HH:mm")}).ToArray()});
 }
 void Pulse(){
   if(!ready)return;
   if(mic!=null)Send(new {tick=Clock(mic.Seconds),level=mic.Level});
   else if(reader!=null)Send(new {play=Clock(reader.CurrentTime.TotalSeconds),position=reader.CurrentTime.TotalSeconds});
 }
 public class Cmd{public string op{get;set;}public int i{get;set;}public string text{get;set;}public string value{get;set;}public double sec{get;set;}}
 void Command(Cmd c,string path){
   if(testing&&!new[]{"ready","page","Style","Theme","Size","Source","add","remove","draft","keyStart","key","keyCancel"}.Contains(c.op))return;
   int i=c.i;Entry e=i>=0&&i<entries.Count?entries[i]:null;
   switch(c.op){
     case "ready":if(ready)return;ready=true;Draw();if(testing)TestStudio();return;
     case "updates":Process.Start("https://github.com/lilkirkuz/Voxlet#windows");return;
     case "min":WindowState=WindowState.Minimized;return;
     case "max":WindowState=WindowState==WindowState.Maximized?WindowState.Normal:WindowState.Maximized;return;
     case "close":Close();return;
     case "page":page=Math.Max(0,Math.Min(6,i));Draw();return;
     case "record":Toggle(page==2);return;
     case "pause":if(mic!=null)mic.paused=!mic.paused;Draw();return;
     case "cancel":Finish(true);return;
     case "preview":if(mic==null)ShowHud(true);return;
     case "import":Import(page==2);return;
     case "drop":if(path!=null)Import(page==2,path);return;
     case "draft":draft=c.text;return;
     case "copy":if(Copy(c.text))Send(new{message="Текст скопирован"});return;
     case "name":if(e!=null&&!string.IsNullOrWhiteSpace(c.text))e.Title=c.text.Trim();break;
     case "play":if(e!=null&&HasAudio(e))Play(e,Math.Max(0,Math.Min(e.Duration,c.sec)),c.value=="seek");return;
     case "stop":StopPlay();Draw();return;
     case "delete":if(e!=null)Delete(e);return;
     case "export":if(e!=null)Export(e,c.value=="time");return;
     case "access":Process.Start(new ProcessStartInfo("ms-settings:privacy-microphone"){UseShellExecute=true});return;
     case "folder":Directory.CreateDirectory(dir);Process.Start("explorer.exe","\""+dir+"\"");return;
     case "add":if(!string.IsNullOrWhiteSpace(c.text)&&!string.IsNullOrWhiteSpace(c.value))cfg.Rules.Add(new Rule{From=c.text.Trim(),To=c.value.Trim()});break;
     case "remove":if(i>=0&&i<cfg.Rules.Count)cfg.Rules.RemoveAt(i);break;
     case "Style":cfg.Style=i%3;break;
     case "Theme":cfg.Theme=i%3;break;
     case "Size":cfg.Size=i%3;break;
     case "Source":if(mic==null)cfg.Source=i%3;break;
     case "Hold":cfg.Hold=!cfg.Hold;break;
     case "Hide":cfg.Hide=!cfg.Hide;break;
     case "Background":cfg.Background=!cfg.Background;break;
     case "CopyOnly":cfg.CopyOnly=!cfg.CopyOnly;break;
     case "KeepMeet":if(!cfg.Hide)cfg.KeepMeet=!cfg.KeepMeet;break;
     case "KeepMic":if(!cfg.Hide)cfg.KeepMic=!cfg.KeepMic;break;
     case "F5":cfg.F5=!cfg.F5;Bind();break;
     case "keyStart":BeginPick();return;
     case "keyCancel":CancelPick();return;
     case "key":SetShortcut(i,(int)c.sec);return;
     default:return;
   }
   Save();Draw();
 }
}
