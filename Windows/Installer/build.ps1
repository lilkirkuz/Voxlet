param([string]$Compiler='ISCC.exe',[string]$Packages,[switch]$Isolated)
$ErrorActionPreference='Stop'
$windows=Split-Path $PSScriptRoot -Parent
$output=Join-Path $windows 'build\installers'
if($Isolated){$output=Join-Path $output 'qa'}
New-Item -Type Directory -Force $output | Out-Null
$base=@('Voxlet.exe','Voxlet.exe.config','README.txt','TinyASR-LICENSE.txt','bin\voxlet-asr.exe','Assets\ru.tzf','Assets\vad.onnx','Assets\LICENSE','Assets\Silero-LICENSE.txt')
$extra=@('Feather-LICENSE.txt','Lucide-LICENSE.txt','Manrope-OFL.txt','Microsoft.Web.WebView2.Core.dll','Microsoft.Web.WebView2.Wpf.dll','NAudio-LICENSE.txt','NAudio.dll','WebView2-LICENSE.txt','WebView2-NOTICE.txt','WebView2Loader.dll','web\app.js','web\index.html','web\lucide.min.js','web\manrope.ttf','web\style.css')
foreach($classic in @($false,$true)){
    $name=if($classic){'Voxlet-Classic-0.6-Windows-x64'}else{'Voxlet-0.8-Windows-x64'}
    $root=if($Packages){Join-Path $Packages $name}elseif($classic){Join-Path $windows 'Classic\build\Voxlet'}else{Join-Path $windows 'build\Voxlet'}
    $root=(Resolve-Path -LiteralPath $root).Path
    $paths=$base
    $options=@('/Qp',"/O$output","/I$output")
    if($classic){$options+='/DClassic'}else{$paths+=$extra}
    if($Isolated){$options+='/DIsolated'}
    $list=foreach($file in $paths){
        $src=Join-Path $root $file
        if(!(Test-Path -LiteralPath $src -PathType Leaf)){throw "Missing $src"}
        $dest=Split-Path $file -Parent
        if($dest){$dest='\'+$dest}
        'Source: "'+$src+'"; DestDir: "{app}'+$dest+'"; Flags: ignoreversion'
    }
    $list | Set-Content (Join-Path $output 'files.generated.iss') -Encoding UTF8
    & $Compiler @options (Join-Path $PSScriptRoot 'setup.iss')
    if($LASTEXITCODE){throw 'Inno Setup compilation failed'}
}
