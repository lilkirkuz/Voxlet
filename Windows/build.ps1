$ErrorActionPreference = 'Stop'
Push-Location -LiteralPath $PSScriptRoot
try {
    $shared = Join-Path (Split-Path -Parent $PSScriptRoot) 'Assets'
    $local = Join-Path $PSScriptRoot 'model\Assets'
    $files = @('ru.tzf', 'vad.onnx', 'LICENSE', 'Silero-LICENSE.txt')
    $assets = $null
    foreach ($candidate in @($shared, $local)) {
        $missing = @($files | Where-Object { -not (Test-Path -LiteralPath (Join-Path $candidate $_) -PathType Leaf) })
        if ($missing.Count -eq 0) { $assets = $candidate; break }
    }
    if (-not $assets) { throw 'Missing ru.tzf, vad.onnx, LICENSE or Silero-LICENSE.txt in ../Assets and model/Assets' }
    Write-Host "Using assets from $assets"
    $out = Join-Path $PSScriptRoot 'build\Voxlet'
    New-Item -ItemType Directory -Force -Path "$out\bin","$out\Assets" | Out-Null
    foreach ($file in $files) {
        Copy-Item -LiteralPath (Join-Path $assets $file) -Destination "$out\Assets\$file" -Force
    }
    Copy-Item -LiteralPath tiny\LICENSE -Destination "$out\TinyASR-LICENSE.txt" -Force
    Copy-Item -LiteralPath README.txt -Destination $out -Force
    Copy-Item -LiteralPath app.config -Destination "$out\Voxlet.exe.config" -Force
    Copy-Item -LiteralPath web -Destination $out -Recurse -Force
    Copy-Item lib\* -Destination $out -Force
    cargo +stable-x86_64-pc-windows-gnu build --target-dir build/cargo --release --locked --offline
    if ($LASTEXITCODE) { throw 'Cargo failed' }
    Copy-Item -LiteralPath build\cargo\release\voxlet-asr.exe -Destination "$out\bin" -Force
    $fx = "$env:windir\Microsoft.NET\Framework64\v4.0.30319"
    & "$fx\csc.exe" /nologo /r:System.Runtime.Serialization.dll /target:winexe /platform:x64 /win32manifest:dpi.manifest /win32icon:Voxlet.ico /optimize+ "/out:$out\Voxlet.exe" "/lib:$fx\WPF" /r:PresentationCore.dll,PresentationFramework.dll,WindowsBase.dll,System.Xaml.dll,System.Windows.Forms.dll,System.Drawing.dll /r:lib\NAudio.dll,lib\Microsoft.Web.WebView2.Core.dll,lib\Microsoft.Web.WebView2.Wpf.dll,System.Web.Extensions.dll App.cs UI.cs Audio.cs Releases.cs Updates.cs HudNotice.cs Shortcuts.cs Core.cs Studio.cs Media.cs Tests.cs
    if ($LASTEXITCODE) { throw 'C# failed' }
    Write-Host "Built $out\Voxlet.exe"
} finally { Pop-Location }
