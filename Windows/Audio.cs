using System;
using System.IO;
using System.Text;


using System.Diagnostics;
using System.Runtime.InteropServices;
using System.Threading.Tasks;

class Recorder : IDisposable {
 [StructLayout(LayoutKind.Sequential,Pack=2)]
 struct Format { public ushort tag,channels; public uint rate,bps; public ushort align,bits,extra; }
 [StructLayout(LayoutKind.Sequential)]
 struct Header {public IntPtr data; public int length,recorded; public IntPtr user; public uint flags,loops; public IntPtr next,reserved;}
 [DllImport("winmm.dll")] static extern int waveInOpen(out IntPtr h,uint device,ref Format f,IntPtr cb,IntPtr instance,uint flags);
 [DllImport("winmm.dll")] static extern int waveInPrepareHeader(IntPtr h,IntPtr p,int n);
 [DllImport("winmm.dll")] static extern int waveInUnprepareHeader(IntPtr h,IntPtr p,int n);
 [DllImport("winmm.dll")] static extern int waveInAddBuffer(IntPtr h,IntPtr p,int n);
 [DllImport("winmm.dll")] static extern int waveInStart(IntPtr h);
 [DllImport("winmm.dll")] static extern int waveInReset(IntPtr h);
 [DllImport("winmm.dll")] static extern int waveInClose(IntPtr h);
 IntPtr h;
 int size=Marshal.SizeOf(typeof(Header));

 static void Check(int code){if(code!=0)throw new Exception("Проверьте микрофон и доступ к нему в Windows. Код "+code);}
 static int Open(out IntPtr handle,uint flags){
   var f=new Format{tag=1,channels=1,rate=16000,bps=32000,align=2,bits=16};
   return waveInOpen(out handle,uint.MaxValue,ref f,IntPtr.Zero,IntPtr.Zero,flags);
 }
 public static int Query(){IntPtr unused;return Open(out unused,1);}


 const int Count=32, Block=1600;
 IntPtr[] ptr=new IntPtr[Count], data=new IntPtr[Count];
 int index,prepared;
 MemoryStream stream=new MemoryStream();
 public bool paused;
 public double Level;
 public double Seconds{get{return stream.Length/32000.0;}}
 public Recorder(bool prepareOnly=false){
   try{
     Check(Open(out h,0));
     for(int i=0;i<Count;i++){
       data[i]=Marshal.AllocHGlobal(Block); ptr[i]=Marshal.AllocHGlobal(size);
       Marshal.StructureToPtr(new Header{data=data[i],length=Block},ptr[i],false);
       Check(waveInPrepareHeader(h,ptr[i],size));prepared++;
       Check(waveInAddBuffer(h,ptr[i],size));
     }
     if(!prepareOnly)Check(waveInStart(h));
   }catch{Dispose();throw;}
 }
 byte[] bytes=new byte[Block];
 public void Read(bool end=false){
   Level=0;
   for(int j=0;j<Count;j++){
     var a=(Header)Marshal.PtrToStructure(ptr[index],typeof(Header));
     if((a.flags&1)==0)break;
     if(!paused){
       Marshal.Copy(data[index],bytes,0,a.recorded);
       stream.Write(bytes,0,a.recorded);
       for(int k=0;k<a.recorded-1;k+=2)Level=Math.Max(Level,Math.Abs((int)BitConverter.ToInt16(bytes,k))/32768.0);
     }
     if(!end)Check(waveInAddBuffer(h,ptr[index],size));
     index=(index+1)%Count;
   }
 }
 public byte[] Stop(){Check(waveInReset(h));Read(true);return stream.ToArray();}
 public void Dispose(){
   if(h==IntPtr.Zero)return;
   waveInReset(h);
   for(int i=0;i<prepared;i++)waveInUnprepareHeader(h,ptr[i],size);
   waveInClose(h);h=IntPtr.Zero;
   for(int i=0;i<Count;i++){Marshal.FreeHGlobal(ptr[i]);Marshal.FreeHGlobal(data[i]);}
   stream.Dispose();
 }
 public static byte[] Wave(string path){
   using(var r=new BinaryReader(File.OpenRead(path))){
     var f=r.BaseStream;
     if(r.ReadUInt32()!=0x46464952 || r.ReadUInt32()<4 || r.ReadUInt32()!=0x45564157)throw new Exception("Выберите WAV.");
     int channels=0,hz=0,bits=0,fmt=0;
     while(f.Position+8<=f.Length){
       uint id=r.ReadUInt32();long n=r.ReadUInt32(),next=f.Position+n+(n%2);
       if(n+f.Position>f.Length)break;
       if(id==0x20746D66 && n>=16){
         fmt=r.ReadUInt16();channels=r.ReadUInt16();hz=r.ReadInt32();f.Position+=6;bits=r.ReadUInt16();
         if(fmt==65534 && n>=40){f.Position+=8;fmt=r.ReadUInt16();}
       }
       if(id==0x61746164 && channels>0 && channels<=8 && hz>=8000 && hz<=192000 &&
          ((fmt==1 && (bits==16||bits==24||bits==32||bits==8))||(fmt==3 && bits==32))){
         long frames=n/(channels*bits/8);if(frames>hz*7200L)throw new Exception("Максимум 2 часа.");
         var outbuf=new byte[frames*16000/hz*2];long count=0;double sum=0;int m=0,k=0;
         for(long i=0;i<frames;i++){
           for(int c=0;c<channels;c++){
             sum+=fmt==3?r.ReadSingle()*32768.0:bits==8?(r.ReadByte()-128)*256:bits==16?r.ReadInt16():bits==24?(r.ReadByte()+r.ReadInt16()*256)/256.0:r.ReadInt32()/65536.0;
             m++;
           }
           count+=16000;
           if(count>=hz){
             short v=(short)Math.Max(-32768,Math.Min(32767,Math.Round(sum/m)));
             while(count>=hz){outbuf[k++]=(byte)v;outbuf[k++]=(byte)(v>>8);count-=hz;}
             sum=0;m=0;
           }
         }
         return outbuf;
       }
       f.Position=next;
     }
     throw new Exception("Нужен WAV PCM 8/16/24/32 бит или Float32.");
   }
 }
}
