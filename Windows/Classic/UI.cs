using System;
using System.Windows;
using System.Windows.Controls;
using System.Windows.Input;
using System.Windows.Media;
using System.Windows.Shapes;
using System.Windows.Interop;
using System.Windows.Threading;
using System.Windows.Media.Imaging;
using System.Linq;using System.Globalization;
using System.Collections.Generic;
using System.Diagnostics;
using System.IO;
using Microsoft.Win32;
using Shape=System.Windows.Shapes.Path;
using Path=System.IO.Path;

partial class Main{
 double dx,fh=690;
 Grid client;
 string dictFrom="",dictTo="";
 void InitLayout(){
   var area=SystemParameters.WorkArea;
   MinWidth=Math.Min(774,area.Width);MinHeight=Math.Min(510,area.Height);
   Width=Math.Min(area.Width,916);Height=Math.Min(area.Height,729);
   ResizeMode=ResizeMode.CanResize;
   frame.HorizontalAlignment=HorizontalAlignment.Left;frame.VerticalAlignment=VerticalAlignment.Top;
   client=new Grid{ClipToBounds=true};client.Children.Add(frame);Content=client;
   if(testing){
     WindowStartupLocation=WindowStartupLocation.Manual;Left=-12000;Top=-12000;
     ShowActivated=false;ShowInTaskbar=false;MinWidth=0;MinHeight=0;
     WindowStyle=WindowStyle.None;ResizeMode=ResizeMode.NoResize;
   }
   client.SizeChanged+=(s,e)=>{if(e.NewSize.Width>1&&e.NewSize.Height>1)Reflow(e.NewSize.Width,e.NewSize.Height);};
   PreviewKeyDown+=(s,e)=>{
     if(testing||picking)return;
     int k=KeyInterop.VirtualKeyFromKey(e.Key);
     if(Keyboard.Modifiers==ModifierKeys.Control&&k>=49&&k<=55){Navigate(k-49);e.Handled=true;}
     if(Keyboard.Modifiers==ModifierKeys.Control&&e.Key==Key.O){Import(page==2);e.Handled=true;}
     if(Keyboard.Modifiers==ModifierKeys.None&&!(Keyboard.FocusedElement is TextBox)){
       if(e.Key==Key.PageDown){scroll.PageDown();e.Handled=true;}
       if(e.Key==Key.PageUp){scroll.PageUp();e.Handled=true;}
       if(e.Key==Key.Home){scroll.ScrollToTop();e.Handled=true;}
       if(e.Key==Key.End){scroll.ScrollToBottom();e.Handled=true;}
     }
   };
 }
 void Reflow(double width,double height){
   double zoom=Math.Min(width/900,Math.Min(1.45,Math.Min(Math.Max(1,Math.Sqrt(width/900)),height/390)));
   dx=Math.Max(0,width/zoom-900);fh=height/zoom;
   frame.Width=900+dx;frame.Height=fh;frame.RenderTransform=new ScaleTransform(zoom,zoom);
   if(scroll==null)return;
   var old=Keyboard.FocusedElement as TextBox;
   string name=old==null?null:System.Windows.Automation.AutomationProperties.GetName(old);
   int pos=old==null?0:old.CaretIndex;
   Draw();
   if(old!=null&&!testing){
     var replacement=body.Children.OfType<TextBox>().FirstOrDefault(t=>System.Windows.Automation.AutomationProperties.GetName(t)==name);
     if(replacement!=null){replacement.Focus();replacement.CaretIndex=Math.Min(pos,replacement.Text.Length);}
   }
 }
 void Access(){
   Box(body,23,11,658+dx,126,card,16);
   Glyph(body,"\uE713",37,23,22,24,15,muted);
   L(body,"Средства доступа Windows",65,23,480,24,13,true);
   Box(body,39,55,626+dx,1,line);
   Box(body,39,70,36,36,side,18);Glyph(body,"\uE720",39,70,36,36,17,accent);
   L(body,"Микрофон",86,64,265,24,13,true);
   L(body,"Проверьте доступ для классических приложений",86,89,340+dx,20,12,false,muted);
   Btn(body,"Настройки микрофона",458+dx,73,207,()=>{
     if(testing)return;
     try{Process.Start(new ProcessStartInfo("ms-settings:privacy-microphone"){UseShellExecute=true});}
     catch{MessageBox.Show("Откройте параметры Windows и найдите раздел «Микрофон».","Voxlet");}
   },29,"\uE8A7",13);
 }
 Style scrollStyle;
 void ConfigureScroll(ScrollViewer viewer){
   viewer.PanningMode=PanningMode.VerticalOnly;
   viewer.VerticalContentAlignment=VerticalAlignment.Top;
   viewer.HorizontalContentAlignment=HorizontalAlignment.Left;
   viewer.IsTabStop=false;
   viewer.VerticalScrollBarVisibility=ScrollBarVisibility.Auto;
   viewer.HorizontalScrollBarVisibility=ScrollBarVisibility.Disabled;
   viewer.Resources[SystemParameters.VerticalScrollBarWidthKey]=10.0;
   if(scrollStyle==null){
     const string markup=@"<Style xmlns='http://schemas.microsoft.com/winfx/2006/xaml/presentation' TargetType='ScrollBar'>
     <Setter Property='Width' Value='10'/><Setter Property='Template'><Setter.Value>
     <ControlTemplate TargetType='ScrollBar'><Grid Background='Transparent'>
     <Track Name='PART_Track' Orientation='Vertical' IsDirectionReversed='True'>
       <Track.DecreaseRepeatButton><RepeatButton Focusable='False' Opacity='0' Command='ScrollBar.PageUpCommand'/></Track.DecreaseRepeatButton>
       <Track.Thumb><Thumb MinHeight='18'><Thumb.Template><ControlTemplate TargetType='Thumb'>
         <Border Background='#99898994' Margin='2,1' CornerRadius='3'/>
       </ControlTemplate></Thumb.Template></Thumb></Track.Thumb>
       <Track.IncreaseRepeatButton><RepeatButton Focusable='False' Opacity='0' Command='ScrollBar.PageDownCommand'/></Track.IncreaseRepeatButton>
     </Track></Grid></ControlTemplate></Setter.Value></Setter></Style>";
     scrollStyle=(Style)System.Windows.Markup.XamlReader.Parse(markup);
   }
   viewer.Resources[typeof(System.Windows.Controls.Primitives.ScrollBar)]=scrollStyle;
 }
 string[] names={"Главная","Диктовка","Встречи","Словарь","Помощь","Настройки","Что нового"};
 string[] formats={"Обычная речь","Сообщение","Список"};
 string[] sizes={"Мини","Компактный","Большой"};
 string[] icons={"\uE80F","\uE8BD","\uE716","\uE82D","?","\uE713","\uE7C1"};
 int page;
 Canvas frame=new Canvas(),body;
 ScrollViewer scroll;
 TextBlock counter;
 string fg,muted,bg,card,side,button,hover,line,input,select,accent="27D5FF";
 static Brush B(string s){return new SolidColorBrush((Color)ColorConverter.ConvertFromString("#"+s));}
 void Palette(){
   bool light=cfg.Theme==1||(cfg.Theme==0&&Convert.ToInt32(Registry.GetValue(@"HKEY_CURRENT_USER\Software\Microsoft\Windows\CurrentVersion\Themes\Personalize","AppsUseLightTheme",0))==1);
   fg=light?"222222":"EAEAEA";muted=light?"606060":"AFAFAF";bg=light?"FAFAFA":"2D2D2D";card=light?"ECECEC":"393939";
   side=light?"EEEEEE":"3E3E3E";button=light?"DBDBDB":"474747";hover=light?"CDCDCD":"565656";line=light?"CFCFCF":"4B4B4B";
   select=light?"C5DFFF":"324259";input=light?"FFFFFF":"1E1E1E";
 }
 T Put<T>(Canvas parent,T item,double x,double y,double w,double h) where T:FrameworkElement{
   item.Width=w;item.Height=h;Canvas.SetLeft(item,x);Canvas.SetTop(item,y);parent.Children.Add(item);return item;
 }
 Border Box(Canvas p,double x,double y,double w,double h,string c,double r=0,string stroke=null){
   var b=Put(p,new Border{Background=B(c),CornerRadius=new CornerRadius(r)},x,y,w,h);
   if(stroke!=null){b.BorderThickness=new Thickness(1);b.BorderBrush=B(stroke);}return b;
 }
 TextBlock L(Canvas p,string s,double x,double y,double w,double h=22,double size=13,bool bold=false,string color=null,bool center=false){
   if(pill!=p && size==11)size=11.6;
   var t=new TextBlock{Text=s,FontSize=size,FontWeight=bold?FontWeights.Bold:FontWeights.SemiBold,Foreground=B(color??fg),TextAlignment=center?TextAlignment.Center:TextAlignment.Left,TextTrimming=TextTrimming.CharacterEllipsis,IsHitTestVisible=false};
   return Put(p,t,x,y+(h-size*1.36)/2,w,size*1.42+1);
 }
 TextBlock Wrap(Canvas p,string s,double x,double y,double w,double size=13,string color=null){
   var t=Put(p,new TextBlock{Text=s,TextWrapping=TextWrapping.Wrap,FontWeight=FontWeights.SemiBold,FontSize=size,Foreground=B(color??fg),LineHeight=size+7},x,y,w,double.NaN);
   t.Measure(new Size(w,double.PositiveInfinity));return t;
 }
 void Glyph(Canvas p,string s,double x,double y,double w=20,double h=20,double size=14,string c=null){
   var t=L(p,s,x,y+size*.15,w,h,size,false,c,true);t.FontFamily=new FontFamily("Segoe MDL2 Assets");t.FontWeight=FontWeights.Normal;
 }
 Button Hit(Canvas p,double x,double y,double w,double h,Action action,string tip=null,double r=6){
   var edge=new FrameworkElementFactory(typeof(Border));
   edge.SetValue(Border.CornerRadiusProperty,new CornerRadius(r));
   edge.SetValue(Border.BackgroundProperty,new TemplateBindingExtension(Control.BackgroundProperty));
   edge.SetValue(Border.BorderBrushProperty,new TemplateBindingExtension(Control.BorderBrushProperty));
   edge.SetValue(Border.BorderThicknessProperty,new Thickness(1.5));
   var a=Put(p,new Button{Template=new ControlTemplate(typeof(Button)){VisualTree=edge},Background=Brushes.Transparent,BorderBrush=Brushes.Transparent,Cursor=Cursors.Hand,ToolTip=tip,FocusVisualStyle=null},x,y,w,h);
   System.Windows.Automation.AutomationProperties.SetName(a,tip??"Открыть");
   a.MouseEnter+=delegate{a.Background=B("198FBAFF");};a.MouseLeave+=delegate{a.Background=Brushes.Transparent;};
   a.GotKeyboardFocus+=delegate{a.BorderBrush=B("449FFF");a.BringIntoView();};
   a.LostKeyboardFocus+=delegate{a.BorderBrush=Brushes.Transparent;};
   a.Click+=delegate{if(!testing)action();};
   return a;
 }
 TextBlock Btn(Canvas p,string s,double x,double y,double w,Action act,double h=24,string icon=null,double size=13,string fill=null,double r=6){
   Box(p,x,y,w,h,fill??button,r);
   if(icon=="\uE7C8"){Box(p,x+14,y+8,14,14,button,7,fg);Box(p,x+18,y+12,6,6,fg,3);}else if(icon!=null)Glyph(p,icon,x+7,y,20,h,size);
   var label=L(p,s,x+(icon==null?0:21),y,w-(icon==null?0:24),h,size,false,null,true);
   Hit(p,x,y,w,h,act,s,r);return label;
 }
 void IB(Canvas p,string glyph,double x,double y,Action a,string tip,double size=14){
   Glyph(p,glyph,x,y,22,24,size,muted);Hit(p,x,y,22,24,a,tip);
 }
 TextBox Field(Canvas p,string s,string placeholder,double x,double y,double w,double h=26,bool multi=false,bool plain=false){
   if(!plain)Box(p,x,y,w,h,input,6,line);
   var text=Put(p,new TextBox{Text=s,Background=Brushes.Transparent,Foreground=B(fg),CaretBrush=B(fg),BorderThickness=new Thickness(0),Padding=new Thickness(0),FontSize=13,FontWeight=FontWeights.SemiBold,AcceptsReturn=multi,TextWrapping=multi?TextWrapping.Wrap:TextWrapping.NoWrap,VerticalContentAlignment=multi?VerticalAlignment.Top:VerticalAlignment.Center,VerticalScrollBarVisibility=multi?ScrollBarVisibility.Auto:ScrollBarVisibility.Hidden},x+5,y+(multi?4:0),w-10,h-(multi?8:0));
   System.Windows.Automation.AutomationProperties.SetName(text,placeholder);
   var hint=L(p,placeholder,x+7,y+(multi?4:0),w-12,multi?18:h,13,false,muted);
   Action update=()=>hint.Visibility=text.Text.Length==0?Visibility.Visible:Visibility.Hidden;
   text.TextChanged+=delegate{update();};update();return text;
 }
 void Seg(Canvas p,string[] options,int pick,double x,double y,double w,Action<int> change){
   Box(p,x,y,w,24,button,6);
   double sw=w/options.Length;
   for(int i=0;i<options.Length;i++){
     int j=i;
     if(i==pick)Box(p,x+i*sw,y,sw,24,fg=="EAEAEA"?"606060":"FFFFFF",6);
     else if(i>0 && i-1!=pick)Box(p,x+i*sw,y+5,1,14,hover);
     L(p,options[i],x+i*sw,y,sw,24,13,false,null,true);Hit(p,x+i*sw,y,sw,24,()=>change(j),options[i]);
   }
 }
 void Switch(Canvas p,string s,double x,double y,double label,bool on,Action a){
   L(p,s,x,y,label,24);Box(p,x+label,y,54,24,on?"1686F7":hover,12);
   Box(p,x+label+(on?20:2),y+2,32,20,"E8E8E8",10);Hit(p,x,y,label+54,24,()=>{a();Save();Draw();},s+(on?" · включено":" · выключено"),12);
 }
 void Menu(Canvas p,string[] items,int picked,double x,double y,double w,Action<int> act){
   Box(p,x,y,w,24,button,6);L(p,items[picked],x+10,y,w-29,24);Glyph(p,"\uE70D",x+w-23,y,19,24,10);
   var hit=Hit(p,x,y,w,24,()=>{},items[picked]);
   hit.Click+=(o,e)=>{
     var list=new ContextMenu{PlacementTarget=hit,Placement=System.Windows.Controls.Primitives.PlacementMode.Bottom};
     for(int i=0;i<items.Length;i++){int j=i;var a=new MenuItem{Header=items[i],IsChecked=i==picked};a.Click+=delegate{act(j);};list.Items.Add(a);}
     list.IsOpen=true;
   };
 }
 void Navigate(int n){page=n;query="";if(picking){picking=false;Bind();}Draw(true);}
 void Draw(bool first=false){
   double offset=first||scroll==null?0:scroll.VerticalOffset;
   Palette();frame.Children.Clear();frame.Background=B(bg);counter=null;
   Box(frame,0,0,185,fh,side);Box(frame,185,0,1,fh,"767676");
   int btm=(int)fh-165;int[] ys={53,98,133,168,btm,btm+35,btm+70};
   string[] colors={"FF8C26","088BFF","00CBDC","6877FF",button,button,button};
   for(int i=0;i<7;i++){
     int j=i,y=ys[i];if(page==i)Box(frame,12,y,161,35,hover,11);
     Box(frame,20,y+8,19,19,colors[i],i<4?5:10);
     NavIcon(i,y);

     L(frame,names[i],45,y,124,35,13,true);Hit(frame,12,y,161,35,()=>Navigate(j),names[i]+" · Ctrl + "+(i+1),11);
   }
   Wave(frame,63,fh-23,5,3,13,muted);L(frame,"voxlet",85,fh-35,70,24,13,true,muted);
   L(frame,names[page],210,0,300,53,16,true);
   if(page<2){
     IB(frame,"\uE896",760+dx,15,()=>Import(false),"Расшифровать WAV",13);
     counter=Btn(frame,busy?"Распознаю…":mic!=null?Clock(mic.Seconds):"Записать",786+dx,17,90,()=>Toggle(),20,mic==null?"\uE720":"\uE71A",11,mic!=null?"A62C34":side,5);
   }
   scroll=Put(frame,new ScrollViewer{VerticalScrollBarVisibility=ScrollBarVisibility.Hidden,HorizontalScrollBarVisibility=ScrollBarVisibility.Disabled},186,53,714+dx,fh-53);ConfigureScroll(scroll);
   body=new Canvas{HorizontalAlignment=HorizontalAlignment.Left,VerticalAlignment=VerticalAlignment.Top,Width=704+dx,Height=fh-53,Background=B(bg)};scroll.Content=body;
   switch(page){case 0:Home();break;case 1:Dict();break;case 2:Meet();break;case 3:Vocabulary();break;case 4:Help();break;case 5:Settings();break;case 6:News();break;}
   scroll.ScrollToVerticalOffset(offset);
   if(!bound&&!picking)L(frame,"Сочетание занято",485,0,180,53,12,false,"FF9268");
   if(busy&&page>2)L(frame,"Распознаю…",750,0,130,53,12,false,muted);
 }
 void Wave(Canvas p,double x,double y,int count,double step,double h,string color){
   for(int i=0;i<count;i++){double v=h*(.25+.75*Math.Abs(Math.Sin(i*1.44)));Box(p,x+i*step,y-v/2,2,v,color,1);}
 }
 void Pill(double y){
   Box(body,23,y,658+dx,137,card,16);
   Wave(body,40,y+28,5,3,14,muted);L(body,"Индикатор записи",63,y+16,330,24,13,true);
   Btn(body,"Предпросмотр",546+dx,y+16,119,()=>{if(mic==null)ShowHud(true);});
   for(int i=0;i<3;i++){
     int j=i;double x=39+(212+dx/3)*i;double width=new[]{51,78,108}[i],height=new[]{20,23,27}[i];
     Box(body,x,y+52,204+dx/3,69,cfg.Size==i?select:side,10,cfg.Size==i?"168BFF":null);
     Box(body,x+dx/6+102-width/2,y+76-height/2,width,height,"000000",14);
     int n=4+i*2;Wave(body,x+dx/6+97-(n-1)*2.5,y+76,n,5,14,accent);
     Box(body,x+dx/6+101+(n-1)*2.5,y+73,5,5,"FF3B30",3);
     L(body,sizes[i],x,y+94,204+dx/3,21,12,false,null,true);
     Hit(body,x,y+52,204+dx/3,69,()=>{cfg.Size=j;Save();Draw();},sizes[i]+(cfg.Size==i?" · выбрано":""),10);
   }
 }
 void PickResult(bool success){Draw();}
 void ShortcutRow(int y){
   L(body,picking?"Нажми и отпусти клавишу · Esc отмена":"Горячая клавиша",39,y,266,24,picking?12:13);
   Btn(body,picking?"Нажми клавиши…":Shortcut+"  ✎",308+dx,y,166,()=>{BeginPick();Draw();Keyboard.ClearFocus();Focus();},24,null,12);
   Menu(body,new[]{"Нажатие","Удержание"},cfg.Hold?1:0,482+dx,y,138,i=>{cfg.Hold=i==1;Save();Draw();});
   IB(body,"\uE777",633+dx,y,()=>{cfg.Mods=3;cfg.Key=86;cfg.Hold=false;picking=false;Bind();Save();Draw();},"Вернуть Ctrl + Alt + V");
   Switch(body,"Назначить Voxlet на F5 для диктовки",39,y+39,302,cfg.F5,()=>{cfg.F5=!cfg.F5;Bind();});
   L(body,picking&&keyError!=""?keyError:"F5 запускает Voxlet, пока приложение открыто.",39,y+67,490,20,11,false,picking?"FF9268":muted);
   Btn(body,"Освободить F5",541+dx,y+69,124,()=>{cfg.F5=false;Bind();Save();Draw();},20,null,11);
 }
 void Dict(){
   L(body,"Режим диктовки",23,9,330,21,13,true);Box(body,23,43,658+dx,84,card,16);
   L(body,"Формат текста",39,59,101,24);
   Seg(body,formats,cfg.Style,142,59,328,i=>{cfg.Style=i;Save();Draw();});
   L(body,new[]{"Пунктуация и регистр от TinyASR.","Строчные буквы без точки в конце.","Разделение предложений на пункты."}[cfg.Style],39,92,610,22,13,false,muted);
   L(body,"Распознавание",23,141,340,21,13,true);Box(body,23,175,658+dx,308,card,16);
   string[] rows={"Голосовая модель   TinyASR · INT4","Язык   Русский","Микрофон   Системный микрофон"};
   for(int i=0;i<3;i++){L(body,rows[i],39,175+i*49,626+dx,49,13,false,null,true);Box(body,39,223+i*49,626+dx,1,line);}
   ShortcutRow(338);Switch(body,"Записывать только при удержании",39,443,231,cfg.Hold,()=>cfg.Hold=!cfg.Hold);
   Pill(499);body.Height=662;
   if(draft!=""){var t=Wrap(body,draft,39,665,620);body.Height=700+t.DesiredSize.Height;}
 }
 void Settings(){
   Access();int start=body.Children.Count;
   Pill(11);L(body,"Управление",23,164,300,22,13,true);Box(body,23,196,658+dx,343,card,16);
   L(body,"Оформление",39,212,92,24);
   Menu(body,new[]{"Системное","Светлое","Тёмное"},cfg.Theme,130,212,118,i=>{cfg.Theme=i;Save();Draw();});
   Box(body,39,251,626+dx,1,line);ShortcutRow(267);
   Switch(body,"Записывать при удержании",39,370,185,cfg.Hold,()=>cfg.Hold=!cfg.Hold);
   Switch(body,"Запускать в фоне без главного окна",39,409,239,cfg.Background,()=>cfg.Background=!cfg.Background);
   Switch(body,"Только копировать вместо автовставки",39,448,259,cfg.CopyOnly,()=>cfg.CopyOnly=!cfg.CopyOnly);
   Wrap(body,"Для вставки начни диктовку горячей клавишей в другом приложении. Если окно изменилось, вставь текст с помощью Ctrl + V.",39,489,620,13,muted);
   Box(body,23,555,658+dx,145,card,16);
   Switch(body,"Не сохранять новые записи в истории",39,571,252,cfg.Hide,()=>cfg.Hide=!cfg.Hide);
   L(body,"Аудио не сохраняется. История содержит только текст и таймкоды.",39,610,615,24,13,false,muted);
   Btn(body,"Открыть папку истории",39,652,190,()=>{Directory.CreateDirectory(dir);Process.Start("explorer.exe","\""+dir+"\"");});
   for(int i=start;i<body.Children.Count;i++){var el=body.Children[i];Canvas.SetTop(el,Canvas.GetTop(el)+142);}
   body.Height=850;
 }


 void Home(){
   var items=cfg.History.Where(e=>!e.Meeting).ToList();
   int n=items.Sum(e=>e.Text.Split((char[])null,StringSplitOptions.RemoveEmptyEntries).Length);
   Box(body,23,11,658+dx,68,card,16).CornerRadius=new CornerRadius(16,16,5,5);
   Box(body,23,84,658+dx,42,card,16).CornerRadius=new CornerRadius(5,5,16,16);
   string[] heads={"Сочетание клавиш","Микрофон","Статистика"};
   for(int i=0;i<3;i++)L(body,heads[i],39+i*(209+dx/3),18,205,21,11,true,muted);
   L(body,cfg.Hold?"Зажми":"Нажми",39,44,55,24);
   Btn(body,(cfg.F5?"F5 · ":"")+Shortcut,91,44,135,()=>Navigate(1),24,null,12);
   Glyph(body,"\uE7F6",245+dx/3,44,20,24);L(body,"Системный микрофон",270+dx/3,44,179,24);
   string plural=(n%100>=11&&n%100<=14)?"слов":n%10==1?"слово":n%10>=2&&n%10<=4?"слова":"слов";
   L(body,n+" "+plural+"     "+(int)(60*n/Math.Max(1,items.Sum(e=>e.Duration)))+" слов/мин",457+2*dx/3,44,202,24);
   L(body,"TinyASR",39,88,264,17,13,true);L(body,"Русский · На устройстве",39,105,270,16,11,false,muted);
   Menu(body,formats,cfg.Style,488+dx,93,145,i=>{cfg.Style=i;Save();Draw();});
   IB(body,"\uE9E9",643+dx,93,()=>Navigate(1),"Настроить диктовку");
   Box(body,23,142,658+dx,82,card,12,"3275B7");
   var edit=Field(body,draft,"Здесь появится текст диктовки",30,150,586+dx,66,true,true);
   edit.TextChanged+=delegate{draft=edit.Text;};
   IB(body,"\uE8C8",620+dx,150,()=>Copy(draft),"Скопировать");IB(body,"\uE711",646+dx,150,()=>{edit.Clear();},"Очистить");
   L(body,"Диктовки",23,248,300,25,13,true);
   if(items.Count==0){
     Wave(body,338+dx/2,340,7,5,28,accent);
     L(body,cfg.Hide?"История выключена":"Здесь появятся последние диктовки",23,367,658+dx,24,13,false,muted,true);
     Btn(body,cfg.Hide?"Открыть настройки":"Расшифровать файл…",265+dx/2,404,174,()=>{if(cfg.Hide)Navigate(5);else Import(false);});return;
   }
   var search=Field(body,query,"Поиск",526+dx,247,155);
   var list=Put(body,new Canvas(),23,284,658+dx,325);
   Action render=()=>{
     list.Children.Clear();int y=0;
     foreach(var e in items.Where(Match)){
       var a=e;Box(list,0,y,658+dx,83,card,14);
       L(list,e.Title+"     "+e.Stamp+"     "+Clock(e.Duration),15,y+9,541,21,11,true,muted);
       var txt=Wrap(list,e.Text,15,y+35,626);txt.MaxHeight=40;
       Hit(list,4,y+28,650+dx,53,()=>Detail(a),"Открыть запись");
       IB(list,"\uE8C8",584+dx,y+6,()=>Copy(a.Text),"Скопировать");IB(list,"\uE74D",619+dx,y+6,()=>Delete(a),"Удалить");y+=91;
     }
     list.Height=y;body.Height=Math.Max(fh-53,y+310);
   };search.TextChanged+=delegate{query=search.Text;render();};render();
 }
 bool Match(Entry e){return (e.Title+" "+e.Text).IndexOf(query,StringComparison.CurrentCultureIgnoreCase)>=0;}
 void Delete(Entry e){
   if(MessageBox.Show(this,"Удалить запись и её расшифровку?","Voxlet",MessageBoxButton.YesNo)!=MessageBoxResult.Yes)return;
   cfg.History.Remove(e);if(selected==e)selected=null;Save();Draw();
 }
 void Export(Entry e,bool stamps){
   var d=new SaveFileDialog{FileName="Voxlet "+e.Date.ToString("yyyy-MM-dd HH-mm"),Filter="Текст|*.txt"};
   if(d.ShowDialog()==true){try{File.WriteAllText(d.FileName,stamps?e.Timed:e.Text,System.Text.Encoding.UTF8);}catch(Exception ex){MessageBox.Show(ex.Message);}}
 }
 void Detail(Entry e){
   var c=new Canvas{Width=560,Height=400,Background=B(bg)};
   var win=new Window{Owner=this,Content=c,Title=e.Title,WindowStartupLocation=WindowStartupLocation.CenterOwner,SizeToContent=SizeToContent.WidthAndHeight,ResizeMode=ResizeMode.NoResize};
   L(c,e.Stamp+"    "+Clock(e.Duration),18,12,300,26,13,true);
   var field=Field(c,e.Text,"",18,56,524,276,true);field.IsReadOnly=true;
   bool stamps=false;
   Btn(c,"Таймкоды",398,14,144,()=>{stamps=!stamps;field.Text=stamps?e.Timed:e.Text;});
   Btn(c,"Скопировать",18,352,135,()=>Copy(field.Text));Btn(c,"Экспорт…",165,352,105,()=>Export(e,stamps));Btn(c,"Готово",440,352,102,()=>win.Close());
   win.ShowDialog();
 }
 void Meet(){
   bool live=mic!=null&&meeting;
   double mh=Math.Max(280,fh-157),mid=mh/2-266.5;body.Height=mh+104;
   Box(body,22,0,670+dx,68,card,16);Box(body,38,16,36,36,side,18);Glyph(body,"\uE720",38,16,36,36,16,live?"FF4949":accent);
   L(body,live?(mic.paused?"На паузе":"Идёт запись"):"Системный микрофон",86,14,295,22,13,true);
   var info=L(body,live?Clock(mic.Seconds):"Микрофон · "+(cfg.Hide?"История выключена":"Только текст"),86,35,300,18,11,true,muted);
   if(live){
     counter=info;
     Btn(body,mic.paused?"Продолжить":"Пауза",397+dx,19,126,()=>{mic.paused=!mic.paused;Draw();},30,null,13,button,16);
     Btn(body,"Завершить",534+dx,19,142,()=>Finish(false),30,null,13,"B43939",16);
   }else{
     Btn(body,"Импорт",421+dx,19,99,()=>Import(true),30,"\uE896",13,button,16);
     Btn(body,busy?"Распознаю…":"Новая встреча",533+dx,19,143,()=>{if(mic==null)Toggle(true);},30,"\uE7C8",13,button,16);
   }
   var entries=cfg.History.Where(e=>e.Meeting).ToList();
   if(selected!=null&&!entries.Contains(selected))entries.Insert(0,selected);
   if(entries.Count==0){
     Put(body,new Rectangle{Stroke=B(hover),StrokeThickness=1,RadiusX=16,RadiusY=16,StrokeDashArray=new DoubleCollection{5,5}},22,82,670+dx,mh);
     Wave(body,342+dx/2,299+mid,5,6,36,accent);Glyph(body,"\uE720",363+dx/2,297+mid,21,22,19,accent);
     L(body,live?"Запись встречи":"Перетащи аудиофайл WAV сюда",22,332+mid,670+dx,28,15,true,null,true);
     L(body,live?"После остановки здесь появится расшифровка.":"Или начни встречу с микрофона. Речь распознаётся на этом ПК.",22,367+mid,670+dx,22,13,false,muted,true);
     if(!live)Switch(body,"Не сохранять расшифровки в истории",203+dx/2,398+mid,255,cfg.Hide,()=>cfg.Hide=!cfg.Hide);
     return;
   }
   Box(body,22,82,670+dx,mh,fg=="EAEAEA"?"353535":card,16);Box(body,232,82,1,mh,line);
   var search=Field(body,query,"Поиск по встречам",32,92,190);
   var viewer=Put(body,new ScrollViewer{VerticalScrollBarVisibility=ScrollBarVisibility.Hidden},32,126,201,mh-56);ConfigureScroll(viewer);
   var list=new Canvas{Width=190,HorizontalAlignment=HorizontalAlignment.Left,VerticalAlignment=VerticalAlignment.Top};viewer.Content=list;
   var detail=Put(body,new Canvas(),249,94,430+dx,mh-25);
   Action render=null;
   render=()=>{
     list.Children.Clear();detail.Children.Clear();int y=0;
     var current=entries.Where(Match).ToList();var active=current.Contains(selected)?selected:current.FirstOrDefault();
     foreach(var ent in current){
       var a=ent;
       if(a==active)Box(list,0,y,190,56,select,10);
       L(list,a.Stamp,10,y+7,132,19,11,true,muted);L(list,Clock(a.Duration),145,y+7,44,19,11,true,muted);
       L(list,a.Title,10,y+28,170,21,13,true);
       Hit(list,0,y,190,56,()=>{selected=a;timed=true;render();},a.Title,10);y+=60;
     }
     list.Height=y;
     if(active==null){L(detail,"Совпадений нет",0,200,420,20,13,false,muted,true);return;}
     var e=active;
     var title=L(detail,e.Title,0,0,276,26,13,true);
     title.Measure(new Size(276,26));double pen=Math.Min(274,new FormattedText(e.Title,CultureInfo.CurrentCulture,FlowDirection.LeftToRight,new Typeface("Segoe UI Bold"),13,B(fg),1.0).Width+6);
     Glyph(detail,"\uE70F",pen,1,20,24,11,muted);
     Hit(detail,0,0,301,26,()=>{
       var rename=Field(detail,e.Title,"Название",0,0,300);
       rename.Focus();rename.SelectAll();bool done=false;
       Action commit=()=>{if(done)return;done=true;if(rename.Text.Trim()!="")e.Title=rename.Text.Trim();Save();render();};
       rename.KeyDown+=(o,k)=>{if(k.Key==Key.Enter)commit();if(k.Key==Key.Escape){done=true;render();}};rename.LostKeyboardFocus+=delegate{commit();};
     },"Переименовать");
     IB(detail,"\uE8C8",361+dx,1,()=>Copy(e.Text),"Скопировать");IB(detail,"\uE72D",384+dx,1,()=>Export(e,timed),"Экспорт");IB(detail,"\uE74D",407+dx,1,()=>Delete(e),"Удалить");
     L(detail,e.Stamp+" · "+Clock(e.Duration),0,30,428,20,11,true,muted);
     Seg(detail,new[]{"По времени","Текст"},timed?0:1,0,60,193,i=>{timed=i==0;render();});
     var sv=Put(detail,new ScrollViewer{VerticalScrollBarVisibility=ScrollBarVisibility.Hidden},0,95,436+dx,mh-128);ConfigureScroll(sv);
     var content=new Canvas{Width=425+dx,HorizontalAlignment=HorizontalAlignment.Left,VerticalAlignment=VerticalAlignment.Top};sv.Content=content;double top=0;
     if(timed){
       foreach(var row in e.Timed.Split('\n')){
         var a=row.Split('\t');L(content,a[0],0,top,44,21,11,true,muted).FontFamily=new FontFamily("Consolas");
         var t=Wrap(content,a[1],44,top,380+dx);top+=t.DesiredSize.Height+11;
       }
     }else top=Wrap(content,e.Text,0,0,420+dx).DesiredSize.Height;
     content.Height=top+6;
   };search.TextChanged+=delegate{query=search.Text;render();};render();
 }
 void Vocabulary(){
   L(body,"Замены текста",23,11,300,20,13,true);Box(body,23,45,658+dx,59,card,16);
   var from=Field(body,dictFrom,"Как слышит модель",39,61,236+dx/2);Glyph(body,"\uE72A",283+dx/2,62,22,24,14,muted);
   var to=Field(body,dictTo,"Как писать",314+dx/2,61,237+dx/2);
   from.TextChanged+=delegate{dictFrom=from.Text;};to.TextChanged+=delegate{dictTo=to.Text;};
   Action add=()=>{if(from.Text.Trim()==""||to.Text.Trim()==""){from.Focus();return;}cfg.Rules.Add(new Rule{From=from.Text.Trim(),To=to.Text.Trim()});dictFrom=dictTo="";Save();Draw();};
   Btn(body,"Добавить",562+dx,62,103,add);to.KeyDown+=(o,e)=>{if(e.Key==Key.Enter)add();};
   int y=120;
   foreach(var item in cfg.Rules){
     var rule=item;Box(body,23,y,658+dx,52,card,16);L(body,item.From,39,y+15,238);Glyph(body,"\uE72A",283+dx/2,y+15,22,22,14,muted);L(body,item.To,314+dx/2,y+15,300);
     IB(body,"\uE738",640+dx,y+14,()=>{cfg.Rules.Remove(rule);Save();Draw();},"Удалить замену");y+=68;
   }
   body.Height=Math.Max(fh-53,y+20);
 }
 void Help(){
   Box(body,23,11,658+dx,239,card,16);L(body,"Как диктовать",39,25,410,22,13,true);
   Wrap(body,"Поставь курсор в поле ввода. "+(cfg.Hold?"Удерживай "+Shortcut+" во время записи.":"Нажми "+Shortcut+" для начала и ещё раз для остановки."),39,61,620);
   Wrap(body,"Крестик отменяет запись. Квадрат завершает её и запускает распознавание. Внутри Voxlet результат появится на главной странице.",39,110,620);
   Wrap(body,"Нажми на текст в истории, чтобы открыть его целиком или экспортировать с таймкодами.",39,164,620);
   Box(body,23,266,658+dx,107,card,16);
   L(body,"Навигация с клавиатуры",39,280,480,22,13,true);
   Wrap(body,"Ctrl + 1–7 — разделы, Ctrl + O — открыть WAV. Tab и Shift + Tab перемещают фокус. Page Up и Page Down прокручивают страницу, Home и End переходят к её краям.",39,314,620+dx);
   Wrap(body,"Речь обрабатывается на этом ПК. Историю можно отключить в настройках.",39,209,620);
 }
 void News(){
   L(body,"Voxlet · Windows 0.4",23,11,500,26,18,true);
   L(body,"Автор Voxlet · @lilkirkuz в Telegram",23,52,420,20,13,false,"389AFF");
   Hit(body,23,50,242,24,()=>Process.Start("https://t.me/lilkirkuz"));
   Box(body,23,90,658+dx,116,card,16);
   L(body,"Версия для Windows · 0.4",39,105,600,22,13,true);
   Wrap(body,"Назначайте правый или левый Ctrl отдельно. Если речи нет, уведомление вверху экрана исчезнет само через три секунды.",39,142,610);
   Btn(body,"Скачать обновления",23,225,200,()=>Process.Start("https://github.com/lilkirkuz/Voxlet#windows"),30);
 }
}
