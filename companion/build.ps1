# Framesmith by generalwrex. Created 2026-12-02.
# Read the LICENSE file before using any of this code.
# Builds Framesmith Companion.exe (into companion\bin) from FramesmithCompanion.cs with Windows' own
# C# compiler and WPF (.NET Framework 4, part of Windows). No downloads. Rerun after changing the .cs.
# The companion's version comes from -Version (the release workflow passes the tag) or else from
# ## Version in Framesmith.toc; it is written into a file in obj (deleted after) and compiled in.
# -Out builds somewhere else (tests use it to make a "newer" copy).
param([string]$Version, [string]$Out)
$ErrorActionPreference = "Stop"
$fw = "C:\Windows\Microsoft.NET\Framework64\v4.0.30319"
if (-not (Test-Path "$fw\csc.exe")) { $fw = "C:\Windows\Microsoft.NET\Framework\v4.0.30319" }
$csc = "$fw\csc.exe"
$wpf = "$fw\WPF"
$here = $PSScriptRoot
$bin = Join-Path $here "bin"
$obj = Join-Path $here "obj"
New-Item -ItemType Directory -Force $bin, $obj | Out-Null
$out = if ($Out) { $Out } else { Join-Path $bin "Framesmith Companion.exe" }

if (-not $Version) {
  $toc = Join-Path (Split-Path $here -Parent) "Framesmith.toc"
  $m = Select-String -Path $toc -Pattern '^##\s*Version\s*:\s*(\S+)' | Select-Object -First 1
  if (-not $m) { throw "no ## Version in $toc" }
  $Version = $m.Matches[0].Groups[1].Value
}
$Version = $Version.Trim() -replace '^[vV]', ''
if ($Version -notmatch '^\d+(\.\d+)*([-+][0-9A-Za-z.\-]+)?$') { throw "odd version '$Version'" }
$nums = @(($Version -split '[-+]')[0].Split('.') | Select-Object -First 4)
while ($nums.Count -lt 4) { $nums += '0' }
$numeric = $nums -join '.'
$verFile = Join-Path $obj ("BuildVersion-" + [guid]::NewGuid().ToString("N") + ".cs")
$verText = @"
// Framesmith by generalwrex. Created 2026-12-02.
// Read the LICENSE file before using any of this code.
// Made by build.ps1: the companion's version.
using System.Reflection;
[assembly: AssemblyTitle("Framesmith Companion")]
[assembly: AssemblyProduct("Framesmith")]
[assembly: AssemblyInformationalVersion("$Version")]
[assembly: AssemblyVersion("$numeric")]
[assembly: AssemblyFileVersion("$numeric")]
namespace Framesmith { public static class Build { public const string Version = "$Version"; } }
"@
[IO.File]::WriteAllText($verFile, $verText)

$icon = Join-Path $here "icon.ico"
$iconArg = if (Test-Path $icon) { "/win32icon:$icon" } else { "" }
$refs = @("/r:$wpf\PresentationFramework.dll", "/r:$wpf\PresentationCore.dll", "/r:$wpf\WindowsBase.dll", "/r:$fw\System.Xaml.dll",
  "/r:System.Windows.Forms.dll", "/r:System.Drawing.dll", "/r:System.Core.dll", "/r:System.Web.Extensions.dll")
& $csc /nologo /target:winexe /optimize+ "/out:$out" $iconArg @refs (Join-Path $here "FramesmithCompanion.cs") $verFile
$code = $LASTEXITCODE
Remove-Item $verFile -ErrorAction SilentlyContinue
if ($code -ne 0) { throw "csc failed ($code)" }
"built $out ($Version)"
