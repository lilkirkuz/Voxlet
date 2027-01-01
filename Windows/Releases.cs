using System;
using System.IO;
using System.Text;
using System.Net;
using System.Security.Cryptography;
using System.Text.RegularExpressions;
using System.Runtime.Serialization;
using System.Runtime.Serialization.Json;

internal static class Releases {
#if CLASSIC
 internal const string Product="Voxlet Classic",Prefix="Voxlet-Classic-";
#else
 internal const string Product="Voxlet",Prefix="Voxlet-";
#endif
 const string Api="https://api.github.com/repos/lilkirkuz/Voxlet/releases?per_page=30";
 const string Assets="https://github.com/lilkirkuz/Voxlet/releases/download/";
 const int Limit=160*1024*1024;
 [DataContract] internal class Release {
   [DataMember] public string tag_name;
   [DataMember] public bool draft;
   [DataMember] public bool prerelease;
   [DataMember] public Asset[] assets;
 }
 [DataContract] internal class Asset {
   [DataMember] public string name;
   [DataMember] public string state;
   [DataMember] public string digest;
   [DataMember] public long size;
   [DataMember] public string browser_download_url;
   public Version Version;
 }
 static Version Normalize(Version v){return new Version(v.Major,v.Minor,Math.Max(0,v.Build),Math.Max(0,v.Revision));}
 internal static Asset Select(Release[] list,Version current){
   Asset best=null;
   foreach(var r in list){
     if(r==null||r.draft||r.prerelease||r.assets==null||
        !Regex.IsMatch(r.tag_name??"",@"\Awindows-v[0-9]+(?:\.[0-9]+){1,3}\z"))continue;
     foreach(var a in r.assets){
       if(a==null||a.state!="uploaded"||a.size<=0||a.size>Limit)continue;
       var m=Regex.Match(a.name??"",@"\A"+Prefix+@"([0-9]+(?:\.[0-9]+){1,3})-Windows-x64-Setup\.exe\z");
       Version version;
       if(!m.Success||!Version.TryParse(m.Groups[1].Value,out version)||
          Normalize(version)<=Normalize(current)||best!=null&&Normalize(version)<=Normalize(best.Version))continue;
       if(a.browser_download_url!=Assets+r.tag_name+"/"+a.name||
          !Regex.IsMatch(a.digest??"",@"\Asha256:[a-fA-F0-9]{64}\z"))continue;
       a.Version=version;best=a;
     }
   }
   return best;
 }
 static void Fetch(string url,Stream output,long limit,Action<int> progress){
   var uri=new Uri(url);
   for(int i=0;i<4;i++){
     if(uri.Scheme!="https"||!uri.IsDefaultPort||uri.UserInfo.Length!=0||
        (uri.Host!="github.com"&&uri.Host!="api.github.com"&&uri.Host!="release-assets.githubusercontent.com"&&uri.Host!="objects.githubusercontent.com"))
         throw new InvalidDataException("Unexpected update host");
     var req=(HttpWebRequest)WebRequest.Create(uri);
     req.AllowAutoRedirect=false;req.UserAgent="Voxlet-Windows";req.Timeout=20000;req.ReadWriteTimeout=30000;
     using(var res=(HttpWebResponse)req.GetResponse()){
       int code=(int)res.StatusCode;
       if(code>=300&&code<400&&res.Headers["Location"]!=null){uri=new Uri(uri,res.Headers["Location"]);continue;}
       if(code!=200||res.ContentLength>limit)throw new InvalidDataException();
       using(var input=res.GetResponseStream()){
         var buffer=new byte[65536];long count=0;int last=-1,n;
         while((n=input.Read(buffer,0,buffer.Length))>0){
           count+=n;if(count>limit)throw new InvalidDataException();
           output.Write(buffer,0,n);
           int pct=(int)(count*100/limit);
           if(progress!=null&&last!=pct){last=pct;progress(pct);}
         }
       }
       return;
     }
   }
   throw new InvalidDataException();
 }
 internal static Asset Check(Version current){
   using(var body=new MemoryStream()){
     Fetch(Api,body,4194304,null);body.Position=0;
     var parser=new DataContractJsonSerializer(typeof(Release[]));
     return Select((Release[])parser.ReadObject(body),current);
   }
 }
 internal static bool Matches(Asset a,Stream input){
   if(input.Length!=a.size)return false;
   input.Position=0;
   using(var sha=SHA256.Create()){
     return String.Equals("sha256:"+BitConverter.ToString(sha.ComputeHash(input)).Replace("-",""),a.digest,StringComparison.OrdinalIgnoreCase);
   }
 }
 internal static FileStream Download(Asset a,Action<int> progress){
   string file=Path.Combine(Path.GetTempPath(),Prefix+"Update-"+Guid.NewGuid().ToString("N")+".exe");
   using(var output=new FileStream(file,FileMode.CreateNew,FileAccess.Write,FileShare.None)){
     try{Fetch(a.browser_download_url,output,a.size,progress);}
     catch{output.Close();File.Delete(file);throw;}
   }
   var locked=new FileStream(file,FileMode.Open,FileAccess.Read,FileShare.Read);
   try{
     if(!Matches(a,locked))throw new InvalidDataException("SHA-256");
     return locked;
   }catch{locked.Dispose();File.Delete(file);throw;}
 }
 internal static string Diagnosis(Exception error){
   var web=error as WebException;
   if(web!=null){
     var response=web.Response as HttpWebResponse;
     if(response!=null){
       int code=(int)response.StatusCode;
       if(code==429||(code==403&&response.Headers["X-RateLimit-Remaining"]=="0"))
         return "Лимит запросов GitHub исчерпан. Повторите позже.";
       if(code==407)return "Прокси требует входа (HTTP 407).";
       return "GitHub вернул HTTP "+code+". Повторите позже.";
     }
     switch(web.Status){
       case WebExceptionStatus.TrustFailure:
       case WebExceptionStatus.SecureChannelFailure:
         return "Ошибка TLS. Проверьте дату, сертификаты Windows и файл Voxlet.exe.config.";
       case WebExceptionStatus.Timeout:return "GitHub не ответил вовремя. Повторите позже.";
       case WebExceptionStatus.NameResolutionFailure:return "DNS не нашёл адрес GitHub.";
       case WebExceptionStatus.ProxyNameResolutionFailure:return "DNS не нашёл адрес прокси.";
       default:return "Ошибка сети: "+web.Status+".";
     }
   }
   if(error is InvalidDataException)
     return error.Message=="SHA-256"?"Контрольная сумма или размер не совпали. Установка отменена.":"Получены недопустимые данные обновления.";
   if(error is SerializationException)return "Не удалось прочитать список версий GitHub.";
   if(error is UnauthorizedAccessException)return "Нет доступа к временной папке Windows.";
   if(error is IOException)return "Не удалось прочитать или записать данные обновления.";
   return "Ошибка обновления: "+error.GetType().Name+".";
 }
 internal static void Test(){
   string tag="windows-v9.1",name=Prefix+"9.1-Windows-x64-Setup.exe";
   var a=new Asset{name=name,state="uploaded",size=3,browser_download_url=Assets+tag+"/"+name,digest="sha256:ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad"};
   var r=new Release{tag_name=tag,assets=new[]{a}};
   var items=new[]{r};var old=new Version(9,0);
   if(Select(items,old)!=a||Select(items,new Version(9,1,0,0))!=null||
     !Matches(a,new MemoryStream(Encoding.ASCII.GetBytes("abc")))||Matches(a,new MemoryStream(new byte[3])))throw new Exception("Update integrity");
   r.prerelease=true;if(Select(items,old)!=null)throw new Exception("Preview");
   r.prerelease=false;r.draft=true;if(Select(items,old)!=null)throw new Exception("Draft");
   r.draft=false;r.tag_name="v1.2.4";if(Select(items,old)!=null)throw new Exception("Mac release");
   r.tag_name=tag;a.browser_download_url="https://example.org/"+name;
   if(Select(items,old)!=null)throw new Exception("Host");
   a.name=(Prefix=="Voxlet-"?"Voxlet-Classic-":"Voxlet-")+"9.1-Windows-x64-Setup.exe";
   a.browser_download_url=Assets+tag+"/"+a.name;
   if(Select(items,old)!=null)throw new Exception("Edition");
   if(ServicePointManager.SecurityProtocol!=(SecurityProtocolType)0&&
      (ServicePointManager.SecurityProtocol&SecurityProtocolType.Tls12)==0)throw new Exception("Legacy TLS defaults");
   if(!Diagnosis(new WebException("private",WebExceptionStatus.SecureChannelFailure)).Contains("TLS")||
      !Diagnosis(new WebException("private",WebExceptionStatus.NameResolutionFailure)).Contains("DNS")||
      !Diagnosis(new InvalidDataException("SHA-256")).Contains("сумма")||
      Diagnosis(new Exception("private")).Contains("private"))throw new Exception("Update diagnostics");
   a.name=Prefix+"9.1-Windows-arm64-Setup.exe";a.browser_download_url=Assets+tag+"/"+a.name;
   if(Select(items,old)!=null)throw new Exception("Architecture");
   Console.WriteLine("PASS stable Windows update selection, version, edition, URL and digest");
 }
}
