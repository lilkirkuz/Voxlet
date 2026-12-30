using System;
using System.Windows;
using System.Windows.Input;
using System.Runtime.InteropServices;
using System.Diagnostics;

partial class Main {
 static readonly string[] sides={"Левый Shift","Правый Shift","Левый Ctrl","Правый Ctrl","Левый Alt","Правый Alt"};
 static bool Single(int vk){return vk>=160&&vk<=165;}
 static bool ValidShortcut(int vk,int mods){
   return mods>=0&&mods<=7&&((Single(vk)&&mods==0)||(vk>=112&&vk<=135)||
     (mods!=0&&((vk>=48&&vk<=57)||(vk>=65&&vk<=90))));
 }
 string Shortcut{get{return Single(cfg.Key)?sides[cfg.Key-160]:
   ((cfg.Mods&2)>0?"Ctrl + ":"")+((cfg.Mods&1)>0?"Alt + ":"")+((cfg.Mods&4)>0?"Shift + ":"")+KeyInterop.KeyFromVirtualKey(cfg.Key);}}

 // Windows x64 RAWINPUTHEADER followed by RAWKEYBOARD. Do not suppress OS shortcuts.
 [StructLayout(LayoutKind.Sequential)]
 struct Device{public ushort Page,Usage;public uint Flags;public IntPtr Target;}
 [StructLayout(LayoutKind.Explicit,Size=40)]
 struct Packet{
   [FieldOffset(0)] public uint Type;
   [FieldOffset(24)] public ushort Scan;
   [FieldOffset(26)] public ushort Flags;
   [FieldOffset(30)] public ushort Key;
 }
 [DllImport("user32.dll")] static extern bool RegisterRawInputDevices(ref Device device,uint count,uint size);
 [DllImport("user32.dll")] static extern uint GetRawInputData(IntPtr input,uint command,out Packet data,ref uint size,uint header);
 bool listening,pressed,blocked,holdStarted;
 readonly Stopwatch pressTime=new Stopwatch();
 bool Listen(bool enable){
   if(testing||enable==listening)return true;
   var device=new Device{Page=1,Usage=6,Flags=enable?0x100u:1u,Target=enable?handle:IntPtr.Zero};
   if(!RegisterRawInputDevices(ref device,1,(uint)Marshal.SizeOf(typeof(Device))))return false;
   listening=enable;return true;
 }
 static int Side(int key,int scan,int flags){
   if(key==16)return scan==54?161:160;
   if(key==17)return (flags&2)!=0?163:162;
   if(key==18)return (flags&2)!=0?165:164;
   return key;
 }
 void RawShortcut(IntPtr input){
   if(!listening||picking||!Single(cfg.Key))return;
   uint size=40;Packet packet;
   if(GetRawInputData(input,0x10000003,out packet,ref size,24)!=40||packet.Type!=1)return;
   bool down=(packet.Flags&1)==0;
   bool match=Side(packet.Key,packet.Scan,packet.Flags)==cfg.Key;
   bool other=false;
   if(match&&down&&!pressed){
     for(int key=160;key<=165;key++)if(key!=cfg.Key&&GetAsyncKeyState(key)<0)other=true;
     other|=GetAsyncKeyState(91)<0||GetAsyncKeyState(92)<0;
   }
   if(ModifierEvent(match,down,other||busy))Toggle(false,true,cfg.Key);
 }
 bool ModifierEvent(bool match,bool down,bool other){
   if(!match){if(pressed&&down)blocked=true;return false;}
   if(down){
     if(!pressed){pressed=true;blocked=other;holdStarted=false;pressTime.Restart();}
     return false;
   }
   bool tap=pressed&&!other&&!blocked&&!cfg.Hold;
   pressed=false;pressTime.Reset();
   return tap;
 }
 bool StartHold(long elapsed){
   if(!pressed||blocked||holdStarted||!cfg.Hold||elapsed<160)return false;
   holdStarted=true;return true;
 }
 void CheckHeldModifier(){
   if(pressed&&StartHold(pressTime.ElapsedMilliseconds)&&mic==null&&GetAsyncKeyState(cfg.Key)<0)
     Toggle(false,true,cfg.Key);
 }

 int candidate;
 string keyError="";
 void Unbind(){
   pressed=false;pressTime.Reset();Listen(false);
   if(testing)return;
   UnregisterHotKey(handle,1);UnregisterHotKey(handle,2);
 }
 void Bind(){
   Unbind();
   if(testing){bound=true;return;}
   bound=Single(cfg.Key)?Listen(true):RegisterHotKey(handle,1,(uint)(cfg.Mods|0x4000),(uint)cfg.Key);
   if(cfg.F5&&!RegisterHotKey(handle,2,0x4000,116)){cfg.F5=false;MessageBox.Show("F5 уже занята.");}
 }
 void BeginPick(){Unbind();candidate=0;keyError="";picking=true;}
 void CancelPick(){
   if(!picking)return;
   picking=false;keyError="";candidate=0;Bind();Draw();PickResult(false);
 }
 void SetShortcut(int vk,int mods){
   if(!picking)return;
   candidate=0;
   if(!ValidShortcut(vk,mods)){
     keyError="Нажмите один Ctrl, Shift, Alt, F1–F24 или сочетание с буквой или цифрой.";
     PickResult(false);return;
   }
   int oldKey=cfg.Key,oldMods=cfg.Mods;bool oldF5=cfg.F5;
   cfg.Key=vk;cfg.Mods=mods;if(vk==116&&mods==0)cfg.F5=false;
   Bind();
   if(!bound){
     Unbind();cfg.Key=oldKey;cfg.Mods=oldMods;cfg.F5=oldF5;
     keyError="Клавиша недоступна. Попробуйте другую.";
     PickResult(false);return;
   }
   picking=false;keyError="";Save();Draw();PickResult(true);
 }
 void OnKey(object sender,KeyEventArgs e){
   if(!picking)return;
   e.Handled=true;if(e.IsRepeat)return;
   var k=e.Key==Key.System?e.SystemKey:e.Key;
   int vk=KeyInterop.VirtualKeyFromKey(k);
   if(k==Key.Escape){CancelPick();return;}
   if(Single(vk)){candidate=candidate==0?vk:-1;return;}
   SetShortcut(vk,(int)Keyboard.Modifiers);
 }
 void OnKeyUp(object sender,KeyEventArgs e){
   if(!picking)return;
   e.Handled=true;
   var k=e.Key==Key.System?e.SystemKey:e.Key;
   int vk=KeyInterop.VirtualKeyFromKey(k);
   if(vk==candidate&&Single(vk))SetShortcut(vk,0);
   else if(Keyboard.Modifiers==ModifierKeys.None)candidate=0;
 }
 void CheckShortcutLogic(){
   bool hold=cfg.Hold;cfg.Hold=false;
   if(Side(17,29,2)!=163||Side(17,29,0)!=162||!ValidShortcut(163,0)||ValidShortcut(86,0)
     ||!ValidShortcut(86,3)||ModifierEvent(false,true,false)||ModifierEvent(true,true,false)
     ||ModifierEvent(true,true,false)||!ModifierEvent(true,false,false))throw new Exception("Ctrl tap");
   ModifierEvent(true,true,false);ModifierEvent(false,true,false);
   if(ModifierEvent(true,false,false))throw new Exception("Ctrl chord");
   cfg.Hold=true;ModifierEvent(true,true,false);
   if(StartHold(100)||!StartHold(170)||StartHold(180)||ModifierEvent(true,false,false))throw new Exception("Ctrl hold");
   cfg.Hold=hold;Console.WriteLine("PASS modifier sides, tap, chord, hold");
 }
}
