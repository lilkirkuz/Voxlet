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
 int page; string fg="FFFFFF"; static Brush B(string s){return new SolidColorBrush((Color)ColorConverter.ConvertFromString("#"+s));}
 T Put<T>(Canvas parent,T item,double x,double y,double w,double h) where T:FrameworkElement{
   item.Width=w;item.Height=h;Canvas.SetLeft(item,x);Canvas.SetTop(item,y);parent.Children.Add(item);return item;
 }
 Border Box(Canvas p,double x,double y,double w,double h,string c,double r=0,string stroke=null){
   var b=Put(p,new Border{Background=B(c),CornerRadius=new CornerRadius(r)},x,y,w,h);
   if(stroke!=null){b.BorderThickness=new Thickness(1);b.BorderBrush=B(stroke);}return b;
 }
 TextBlock L(Canvas p,string s,double x,double y,double w,double h=22,double size=13,bool bold=false,string color=null,bool center=false){
   var t=new TextBlock{Text=s,FontSize=size,FontWeight=bold?FontWeights.Bold:FontWeights.SemiBold,Foreground=B(color??fg),TextAlignment=center?TextAlignment.Center:TextAlignment.Left,TextTrimming=TextTrimming.CharacterEllipsis,IsHitTestVisible=false};
   return Put(p,t,x,y+(h-size*1.36)/2,w,size*1.42+1);
 }
 Border Hit(Canvas p,double x,double y,double w,double h,Action action,string tip=null,double r=6){
   var a=Box(p,x,y,w,h,"00000000",r);a.Cursor=Cursors.Hand;a.ToolTip=tip;a.Focusable=true;
   a.MouseEnter+=delegate{a.Background=B("18FFFFFF");};a.MouseLeave+=delegate{a.Background=Brushes.Transparent;};
   a.MouseLeftButtonUp+=(o,e)=>{e.Handled=true;action();};
   a.KeyDown+=(o,e)=>{if(e.Key==Key.Enter||e.Key==Key.Space){e.Handled=true;action();}};
   return a;
 }
 void Delete(Entry e){
   if(MessageBox.Show(this,"Удалить запись вместе с аудио и расшифровкой?","Voxlet",MessageBoxButton.YesNo)!=MessageBoxResult.Yes)return;
   try{RemoveAudio(e);}catch(Exception ex){MessageBox.Show(ex.Message);return;}
   cfg.History.Remove(e);if(selected==e)selected=null;Save();Draw();
 }
 void Export(Entry e,bool stamps){
   var d=new SaveFileDialog{FileName="Voxlet "+e.Date.ToString("yyyy-MM-dd HH-mm"),Filter="Текст|*.txt"};
   if(d.ShowDialog()==true){try{File.WriteAllText(d.FileName,stamps?e.Timed:e.Text,System.Text.Encoding.UTF8);}catch(Exception ex){MessageBox.Show(ex.Message);}}
 }
}
