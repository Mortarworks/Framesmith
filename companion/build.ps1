# Framesmith by generalwrex. Created 2026-12-02.
# Read the LICENSE file before using any of this code.
# Builds Framesmith Companion.exe (into companion\bin) from FramesmithCompanion.cs with Windows' own
# C# compiler and WPF (.NET Framework 4, part of Windows). No downloads. Rerun after changing the .cs.
$ErrorActionPreference = "Stop"
$fw = "C:\Windows\Microsoft.NET\Framework64\v4.0.30319"
if (-not (Test-Path "$fw\csc.exe")) { $fw = "C:\Windows\Microsoft.NET\Framework\v4.0.30319" }
$csc = "$fw\csc.exe"
$wpf = "$fw\WPF"
$here = $PSScriptRoot
$bin = Join-Path $here "bin"
New-Item -ItemType Directory -Force $bin | Out-Null
$out = Join-Path $bin "Framesmith Companion.exe"
$icon = Join-Path $here "icon.ico"
$iconArg = if (Test-Path $icon) { "/win32icon:$icon" } else { "" }
$refs = @("/r:$wpf\PresentationFramework.dll", "/r:$wpf\PresentationCore.dll", "/r:$wpf\WindowsBase.dll", "/r:$fw\System.Xaml.dll",
  "/r:System.Windows.Forms.dll", "/r:System.Drawing.dll", "/r:System.Core.dll")
& $csc /nologo /target:winexe /optimize+ "/out:$out" $iconArg @refs (Join-Path $here "FramesmithCompanion.cs")
if ($LASTEXITCODE -ne 0) { throw "csc failed ($LASTEXITCODE)" }
"built $out"
