using System;
using System.IO;
using System.Diagnostics;
using System.Threading;
using System.Windows;
using System.Windows.Controls;
using System.Windows.Media;
using System.Runtime.InteropServices;
using NAudio.Wave;
using NAudio.CoreAudioApi;
using System.Linq;

sealed class Capture : IDisposable {
 Recorder input;
 WasapiLoopbackCapture output;
 MemoryStream track=new MemoryStream();
 Stopwatch clock=new Stopwatch();
 ManualResetEvent stopped=new ManualResetEvent(false);
 Exception error;
 object gate=new object();
 int rate,channels,bits;
 bool floating,done,hold;
 long phase;
 double sum,peak;
 int samples;
 public double Level;
 public double Seconds{get{return clock.Elapsed.TotalSeconds;}}
 public bool paused{
   get{return hold;}
   set{lock(gate){
     if(input!=null){input.Read();input.paused=value;}
     if(value)clock.Stop();else clock.Start();hold=value;
   }}
 }
 public Capture(int source){
   try{
     if(source!=1){
       // RecordingStopped must not be posted to the UI thread blocked in Stop.
       var previous=SynchronizationContext.Current;
       try{SynchronizationContext.SetSynchronizationContext(null);output=new WasapiLoopbackCapture();}
       finally{SynchronizationContext.SetSynchronizationContext(previous);}
       var f=output.WaveFormat;rate=f.SampleRate;channels=f.Channels;bits=f.BitsPerSample;
       floating=f.Encoding==WaveFormatEncoding.IeeeFloat || (f is WaveFormatExtensible && ((WaveFormatExtensible)f).SubFormat==new Guid("00000003-0000-0010-8000-00aa00389b71"));
       if(bits!=16&&bits!=24&&bits!=32)throw new Exception("Формат устройства вывода не поддерживается.");
       output.DataAvailable+=BufferReady;
       output.RecordingStopped+=(o,e)=>{error=e.Exception;stopped.Set();};
     }
     if(source!=2)input=new Recorder();
     clock.Start();if(output!=null)output.StartRecording();
   }catch{Dispose();throw;}
 }
 void BufferReady(object sender,WaveInEventArgs e){
   lock(gate){
     if(hold)return;
     var b=e.Buffer;int stride=bits/8;
     long expected=(long)(Seconds*16000)-((long)e.BytesRecorded*16000/(stride*channels*rate));
     if(expected>track.Length/2+2400 && expected<7200L*16000)track.Position=expected*2;
     for(int k=0;k+stride*channels<=e.BytesRecorded;){
       for(int c=0;c<channels;c++,k+=stride){
         sum+=floating?BitConverter.ToSingle(b,k)*32768.0:bits==16?BitConverter.ToInt16(b,k):bits==24?BitConverter.ToInt16(b,k+1):BitConverter.ToInt32(b,k)/65536.0;
         samples++;
       }
       phase+=16000;
       if(phase>=rate){
         short v=(short)Math.Max(-32768,Math.Min(32767,Math.Round(sum/samples)));
         peak=Math.Max(peak,Math.Abs((int)v)/32768.0);
         while(phase>=rate){track.WriteByte((byte)v);track.WriteByte((byte)(v>>8));phase-=rate;}
         sum=0;samples=0;
       }
     }
   }
 }
 public void Read(){
   if(input!=null)input.Read();
   if(output!=null && stopped.WaitOne(0))throw error??new Exception("Устройство вывода отключено.");
   lock(gate){Level=Math.Max(peak,input==null?0:input.Level);peak=0;}
 }
 public byte[] Stop(){
   clock.Stop();
   byte[] m=input==null?null:input.Stop();
   if(output==null)return m;
   output.StopRecording();
   if(!stopped.WaitOne(4000))throw new Exception("Устройство вывода не отвечает.");
   done=true;if(error!=null)throw error;
   long len=Math.Max((long)(Seconds*16000)*2,m==null?0:m.Length);
   if(track.Length<len)track.SetLength(len);
   var a=track.ToArray();
   if(m!=null)for(int k=0;k<m.Length;k+=2){
     int v=Math.Max(-32768,Math.Min(32767,(int)BitConverter.ToInt16(a,k)+BitConverter.ToInt16(m,k)));
     a[k]=(byte)v;a[k+1]=(byte)(v>>8);
   }
   return a;
 }
 public void Dispose(){
   if(input!=null)input.Dispose();
   if(output!=null){if(!done)output.StopRecording();output.Dispose();}
   track.Dispose();
   if(done||output==null||stopped.WaitOne(0))stopped.Dispose();
 }
}
partial class Main{
 static byte[] ImportPcm(string path){
   if(!File.Exists(path)||new Uri(Path.GetFullPath(path)).IsUnc)throw new Exception("Выберите локальный медиафайл.");
   if(Path.GetExtension(path).ToLowerInvariant()==".wav"){
     try{return Recorder.Wave(path);}catch(Exception){}
   }
   try{
     using(var source=new MediaFoundationReader(path))
     using(var converter=new MediaFoundationResampler(source,new WaveFormat(16000,16,1)))
     using(var data=new MemoryStream()){
       byte[] b=new byte[32000];int n;
       while((n=converter.Read(b,0,b.Length))>0){
         if(data.Length+n>230400000)throw new InvalidDataException("Максимум 2 часа.");
         data.Write(b,0,n);
       }
       return data.ToArray();
     }
   }catch(InvalidDataException){throw;}catch(Exception e){throw new Exception("Не удалось прочитать звук. Проверьте аудиодорожку и кодеки Windows.",e);}
 }
 static string AudioFile(Entry e){
   Guid id;if(!Guid.TryParseExact(e.Audio,"N",out id))return null;
   return Path.Combine(dir,id.ToString("N")+".wav");
 }
 static bool HasAudio(Entry e){return File.Exists(AudioFile(e));}
 static void StoreAudio(Entry e,byte[] pcm){
   Directory.CreateDirectory(dir);
   e.Audio=Guid.NewGuid().ToString("N");
   var fileName=AudioFile(e);
   try{using(var w=new WaveFileWriter(fileName,new WaveFormat(16000,16,1)))w.Write(pcm,0,pcm.Length);}
   catch{if(File.Exists(fileName))File.Delete(fileName);e.Audio=null;throw;}
 }
 WaveOutEvent speaker;
 WaveFileReader reader;
 Entry playing;

 void StopPlay(){
   if(speaker!=null){speaker.Stop();speaker.Dispose();speaker=null;}
   if(reader!=null){reader.Dispose();reader=null;}
   playing=null;
 }
 void Play(Entry e,double start=0,bool seek=false){
   if(testing)return;
   bool off=playing==e&&!seek;StopPlay();
   if(off||mic!=null||busy){Draw();return;}
   try{
     reader=new WaveFileReader(AudioFile(e));reader.CurrentTime=TimeSpan.FromSeconds(start);
     speaker=new WaveOutEvent{DesiredLatency=150};speaker.Init(reader);playing=e;speaker.Play();
   }catch(Exception ex){StopPlay();MessageBox.Show(ex.Message,"Voxlet");}
   Draw();
 }
 void PlaybackTick(){
   if(speaker==null)return;
   if(speaker.PlaybackState==PlaybackState.Stopped){StopPlay();Draw();return;}

 }
 void RemoveAudio(Entry e){
   if(playing==e)StopPlay();
   if(HasAudio(e))File.Delete(AudioFile(e));e.Audio=null;
 }
}
