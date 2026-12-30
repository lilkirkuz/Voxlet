using System;
using System.Diagnostics;
using System.IO;
using System.Threading.Tasks;
using System.Windows;
using System.Windows.Controls;
using System.Windows.Media;
using System.Windows.Threading;

partial class Main {
 static readonly Version installed=typeof(Main).Assembly.GetName().Version;
 static FileStream pendingInstaller;
 Window updatePanel;
 bool checking,downloading,exiting;
 Releases.Asset offered;
 bool CanUpdate(){
   if(exiting||busy||mic!=null||picking)return false;
#if !CLASSIC
   if(reader!=null)return false;
#endif
   return true;
 }
 void StartUpdates(){
   if(testing)return;
   Activated+=delegate{if(offered!=null&&!downloading&&updatePanel==null)OfferUpdate();};
   CheckUpdates(false);
 }
 async void CheckUpdates(bool manual){
   if(testing||checking||downloading||exiting)return;
   checking=true;
   if(manual)UpdatePanel("Проверяем обновления…","Ищем стабильную версию на GitHub.",null,null);
   try{
     var release=await Task.Run(()=>Releases.Check(installed));
     if(exiting)return;
     offered=release;
     if(release!=null)OfferUpdate();
     else if(manual)UpdatePanel("Установлена актуальная версия",Releases.Product+" "+installed.ToString(2),null,null);
   }catch{
     if(manual&&!exiting)UpdatePanel("Не удалось проверить обновления","Проверьте подключение к GitHub.","Повторить",()=>CheckUpdates(true));
   }finally{checking=false;}
 }
 void OfferUpdate(){
   if(offered==null||exiting||downloading||!IsVisible||WindowState==WindowState.Minimized)return;
   string title="Доступен "+Releases.Product+" "+offered.Version;
   UpdatePanel(title,"После установки Voxlet перезапустится. История и настройки сохранятся.","Обновить",InstallUpdate);
 }
 TextBlock UpdatePanel(string title,string text,string action,Action click){
   if(updatePanel!=null){updatePanel.Close();updatePanel=null;}
   var area=SystemParameters.WorkArea;
   var window=new Window{Owner=this,Title=title,WindowStyle=WindowStyle.None,ResizeMode=ResizeMode.NoResize,
     ShowActivated=false,ShowInTaskbar=false,AllowsTransparency=true,Background=Brushes.Transparent,
     Width=366,Height=168,WindowStartupLocation=WindowStartupLocation.Manual,Left=area.Right-382,Top=area.Bottom-184};
   var stack=new StackPanel{Margin=new Thickness(18,15,18,13)};
   window.Content=new Border{Background=B("1C1C25"),BorderBrush=B("565367"),BorderThickness=new Thickness(1),CornerRadius=new CornerRadius(16),Child=stack};
   stack.Children.Add(new TextBlock{Text=title,Foreground=Brushes.White,FontWeight=FontWeights.SemiBold,FontSize=16});
   var detail=new TextBlock{Text=text,Foreground=B("D2CFDF"),TextWrapping=TextWrapping.Wrap,FontSize=13,Height=55,Margin=new Thickness(0,8,0,5)};
   stack.Children.Add(detail);
   var row=new StackPanel{Orientation=Orientation.Horizontal,HorizontalAlignment=HorizontalAlignment.Right};
   stack.Children.Add(row);
   Action<string,Action,bool> add=(caption,handler,primary)=>{
     var b=new Button{Content=caption,Margin=new Thickness(8,0,0,0),Padding=new Thickness(14,6,14,6),
       FontSize=13,FontWeight=FontWeights.SemiBold,Background=primary?B("C8B8FF"):B("373746"),
       Foreground=primary?B("14141A"):Brushes.White,BorderThickness=new Thickness(0)};
     var border=new FrameworkElementFactory(typeof(Border));
     border.SetValue(Border.CornerRadiusProperty,new CornerRadius(10));
     border.SetValue(Border.BackgroundProperty,new TemplateBindingExtension(Control.BackgroundProperty));
     border.SetValue(Border.PaddingProperty,new TemplateBindingExtension(Control.PaddingProperty));
     border.AppendChild(new FrameworkElementFactory(typeof(ContentPresenter)));
     b.Template=new ControlTemplate(typeof(Button)){VisualTree=border};
     b.Cursor=System.Windows.Input.Cursors.Hand;
     b.MouseEnter+=delegate{b.Opacity=.82;};b.MouseLeave+=delegate{b.Opacity=1;};
     b.Click+=delegate{handler();};row.Children.Add(b);
   };
   if(!downloading)add(click==null?"Закрыть":"Позже",()=>{offered=null;window.Close();},false);
   if(click!=null)add(action,click,true);
   window.Closed+=delegate{if(updatePanel==window)updatePanel=null;};
   updatePanel=window;
   if(testing){window.Left=-12000;window.Top=-12000;}
   window.Show();return detail;
 }
 async void InstallUpdate(){
   if(testing||downloading||offered==null||exiting)return;
   if(!CanUpdate()){
     UpdatePanel("Обновление отложено","Завершите запись, распознавание или воспроизведение и попробуйте снова.","Обновить",InstallUpdate);return;
   }
   var asset=offered;downloading=true;
   var status=UpdatePanel("Скачиваем "+Releases.Product+" "+asset.Version,"Загрузка с GitHub…",null,null);
   try{
     var installer=await Task.Run(()=>Releases.Download(asset,pct=>Dispatcher.BeginInvoke(new Action(()=>{
       status.Text=pct<100?"Загрузка с GitHub · "+pct+" %":"Проверяем SHA-256…";
     }))));
     if(!CanUpdate()){
       var fileName=installer.Name;installer.Dispose();File.Delete(fileName);
       downloading=false;OfferUpdate();return;
     }
     pendingInstaller=installer;
     downloading=false;Close();
   }catch{
     downloading=false;
     if(!exiting)UpdatePanel("Обновление не установлено","Не удалось скачать или проверить файл. Текущая версия сохранена.","Повторить",InstallUpdate);
   }
 }
 static int CompleteUpdate(int result){
   if(pendingInstaller==null)return result;
   using(pendingInstaller){
     string path=root.TrimEnd(Path.DirectorySeparatorChar);
     bool portable=!File.Exists(Path.Combine(path,"unins000.dat"));
     var info=new ProcessStartInfo(pendingInstaller.Name,"/SILENT /SP- /NORESTART /VOXLETUPDATE=1 /DIR=\""+path+"\""+(portable?" /VOXLETPORTABLE=1":"")){
       UseShellExecute=false,WorkingDirectory=Path.GetDirectoryName(pendingInstaller.Name)};
     using(var setup=Process.Start(info)){}
   }
   return result;
 }
 void TestUpdatePanel(string folder){
   Releases.Test();
   UpdatePanel("Доступен "+Releases.Product+" 9.1","После установки Voxlet перезапустится. История и настройки сохранятся.","Обновить",delegate{});
   updatePanel.UpdateLayout();
   var img=new System.Windows.Media.Imaging.RenderTargetBitmap(366,168,96,96,PixelFormats.Pbgra32);
   img.Render((Visual)updatePanel.Content);
   var encoder=new System.Windows.Media.Imaging.PngBitmapEncoder();
   encoder.Frames.Add(System.Windows.Media.Imaging.BitmapFrame.Create(img));
   using(var f=File.Create(Path.Combine(folder,"update.png")))encoder.Save(f);
   updatePanel.Close();
 }
}
