using System;
using System.Windows;
using System.Windows.Controls;
using System.Windows.Media;
using Shape=System.Windows.Shapes.Path;
partial class Main{
 void NavIcon(int i,double y){
   const string white="FFFFFF";
   if(i==0){
     Put(frame,new Shape{Data=Geometry.Parse("M0,6 L7,0 14,6 13,7 7,2 1,7 Z M2,7 L7,3 12,7 12,13 8,13 8,9 6,9 6,13 2,13 Z M10,0.5 L12,0.5 12,3.4 10,2 Z"),Fill=B(white)},22.5,y+11,15,15);
   }else if(i==1){
     Box(frame,23,y+12,13,10,white,3);
     Put(frame,new Shape{Data=Geometry.Parse("M0,0 L0,4 5,0Z"),Fill=B(white)},25,y+21,5,4);
     for(int k=0;k<3;k++)Box(frame,25+k*3.4,y+16,1.8,1.8,"008DFF",1);
   }else if(i==2){
     Box(frame,24,y+12,4.5,4.5,white,3);Box(frame,30,y+11,5.3,5.3,white,3);
     Box(frame,22,y+18,7,4,white,3);Box(frame,28,y+17.5,9,5,white,3);
   }else if(i==3){
     Box(frame,25,y+11,10,13,white,2);Box(frame,26,y+21,8,1.6,"808DFF",1);Box(frame,27,y+12,1,8,"B4BAFF");
   }else if(i==4)L(frame,"?",20,y,19,35,14,true,muted,true);
   else if(i==5)Glyph(frame,icons[i],20,y,19,35,13,muted);
   else{
     Box(frame,23,y+14,13,3,muted,1);Box(frame,24,y+18,11,6,muted,1);
     Box(frame,29,y+14,1.3,10,button);Box(frame,25,y+10,4.5,4.5,button,3,muted);Box(frame,29.5,y+10,4.5,4.5,button,3,muted);
   }
 }
}
