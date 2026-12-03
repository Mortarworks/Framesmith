# Framesmith by generalwrex. Created 2026-12-02.
# Read the LICENSE file before using any of this code.
# Tests the companion's update side without the window, in a scratch folder:
#  version compares, release JSON parsing (assets, digest, download links), the --version answer,
#  checking a downloaded copy (size, SHA-256, version), the live GitHub check (quiet when there's
#  no release), and the self-update swap done by a running copy on itself, then the .old cleanup.
# Prints "problems: N" at the end (0 = all good).
$ErrorActionPreference = "Stop"
$companion = Split-Path $PSScriptRoot -Parent
$exe = Join-Path $companion "bin\Framesmith Companion.exe"
$work = Join-Path $env:TEMP "framesmith-update-test"
if (Test-Path $work) { Remove-Item -Recurse -Force $work }
New-Item -ItemType Directory -Force $work | Out-Null
$script:problems = 0
$script:n = 0

function Run-Exe($file, $argList) {
  $script:n++
  $rep = Join-Path $work "r$($script:n).txt"
  $p = Start-Process -FilePath $file -ArgumentList ($argList + @("--report", "`"$rep`"")) -Wait -PassThru
  $text = if (Test-Path $rep) { (Get-Content $rep) -join "`n" } else { "" }
  return @{ code = $p.ExitCode; text = $text }
}
function Expect($what, $got, $want) {
  if ($got -match $want) { "ok    $what" } else { "PROBLEM $what`n   got: $got`n  want: $want"; $script:problems++ }
}
function Json($path, $obj) { [IO.File]::WriteAllText($path, ($obj | ConvertTo-Json -Depth 6)) }

# 1. versions
$mine = (Run-Exe $exe @("--version")).text.Trim()
Expect "--version answers" $mine '^\d+\.\d+\.\d+'
foreach ($c in @(@("0.1.0", "0.2.0", "-1"), @("v1.0.0", "1.0", "0"), @("1.0.0-beta", "1.0.0", "-1"), @("1.10.0", "1.9.9", "1"), @("v2.0.0", "v1.99.99", "1"), @("0.1.0", "0.1.0", "0"))) {
  Expect "compare $($c[0]) $($c[1])" (Run-Exe $exe @("--compare", $c[0], $c[1])).text.Trim() ("^" + [regex]::Escape($c[2]) + "$")
}

# 2. release JSON
$good = "https://github.com/generalwrex/Framesmith/releases/download/v9.0.0/Framesmith-Companion.exe"
$rel = Join-Path $work "release.json"
Json $rel @{ tag_name = "v9.0.0"; html_url = "https://github.com/generalwrex/Framesmith/releases/tag/v9.0.0"; published_at = "2026-12-24T10:00:00Z";
  assets = @(@{ name = "Framesmith-v9.0.0.zip"; size = 1000; browser_download_url = "https://github.com/generalwrex/Framesmith/releases/download/v9.0.0/Framesmith-v9.0.0.zip" },
             @{ name = "Framesmith-Companion.exe"; size = 12345; digest = "sha256:abc"; browser_download_url = $good }) }
$r = (Run-Exe $exe @("--release", "`"$rel`"", "--addon", "0.1.0")).text
Expect "release tag" $r 'tag v9\.0\.0'
Expect "release picks the companion exe" $r 'asset Framesmith-Companion\.exe 12345'
Expect "release link is ok" $r 'asset-url-ok yes'
Expect "release digest" $r 'digest sha256:abc'
Expect "companion newer" $r 'companion-newer yes'
Expect "addon newer" $r 'addon-newer yes'
$r = (Run-Exe $exe @("--release", "`"$rel`"", "--addon", "9.0.0", "--companion", "9.0.0")).text
Expect "same version not newer (companion)" $r 'companion-newer no'
Expect "same version not newer (addon)" $r 'addon-newer no'
$rel2 = Join-Path $work "release-noexe.json"
Json $rel2 @{ tag_name = "v0.2.0"; assets = @(@{ name = "Framesmith-v0.2.0.zip"; size = 5; browser_download_url = "https://github.com/x" }) }
Expect "release without the exe" (Run-Exe $exe @("--release", "`"$rel2`"")).text 'asset none'
$rel3 = Join-Path $work "release-evil.json"
Json $rel3 @{ tag_name = "v0.2.0"; assets = @(@{ name = "Framesmith-Companion.exe"; size = 5; browser_download_url = "https://evil.example.com/generalwrex/Framesmith/releases/download/v0.2.0/Framesmith-Companion.exe" }) }
Expect "release link on another host refused" (Run-Exe $exe @("--release", "`"$rel3`"")).text 'asset-url-ok no'
$relMoved = Join-Path $work "release-moved.json"
Json $relMoved @{ tag_name = "v0.3.0"; html_url = "https://github.com/Mortarworks/Framesmith/releases/tag/v0.3.0";
  assets = @(@{ name = "Framesmith-Companion.exe"; size = 5; browser_download_url = "https://github.com/Mortarworks/Framesmith/releases/download/v0.3.0/Framesmith-Companion.exe" }) }
$r = (Run-Exe $exe @("--release", "`"$relMoved`"")).text
Expect "repository moved to an organization" $r 'repo Mortarworks/Framesmith'
Expect "moved repository's download ok" $r 'asset-url-ok yes'
$relMix = Join-Path $work "release-mix.json"
Json $relMix @{ tag_name = "v0.3.0"; html_url = "https://github.com/Mortarworks/Framesmith/releases/tag/v0.3.0";
  assets = @(@{ name = "Framesmith-Companion.exe"; size = 5; browser_download_url = "https://github.com/someoneelse/Framesmith/releases/download/v0.3.0/Framesmith-Companion.exe" }) }
Expect "download from a third repository refused" (Run-Exe $exe @("--release", "`"$relMix`"")).text 'asset-url-ok no'
$rel4 = Join-Path $work "release-notag.json"
Json $rel4 @{ name = "nothing" }
$x = Run-Exe $exe @("--release", "`"$rel4`"")
Expect "release without a tag is an error" "$($x.code) $($x.text)" '^1 ERROR'

# 3. download links
foreach ($c in @(@($good, "asset ok", "host ok"),
                 @("http://github.com/generalwrex/Framesmith/releases/download/v1/a.exe", "asset no", "host no"),
                 @("https://github.com/someoneelse/Framesmith/releases/download/v1/a.exe", "asset no", "host ok"),
                 @("https://github.com:8443/generalwrex/Framesmith/releases/download/v1/a.exe", "asset no", "host no"),
                 @("https://objects.githubusercontent.com/github-production-release-asset/1/2", "asset no", "host ok"),
                 @("https://release-assets.githubusercontent.com/github-production-release-asset/1/2", "asset no", "host ok"),
                 @("https://github.com.evil.example/generalwrex/Framesmith/releases/download/v1/a.exe", "asset no", "host no"))) {
  $t = (Run-Exe $exe @("--url-ok", "`"$($c[0])`"")).text
  Expect "url $($c[0])" $t ($c[1] + "\s+" + $c[2])
}

# 4. a "newer" build, checked the way a download is
$newer = Join-Path $work "new\Framesmith Companion.exe"
New-Item -ItemType Directory -Force (Split-Path $newer) | Out-Null
& (Join-Path $companion "build.ps1") -Version "v9.0.0" -Out $newer | Out-Null
$hash = (Get-FileHash $newer -Algorithm SHA256).Hash.ToLower()
$size = (Get-Item $newer).Length
$relOk = Join-Path $work "release-ok.json"
Json $relOk @{ tag_name = "v9.0.0"; assets = @(@{ name = "Framesmith-Companion.exe"; size = $size; digest = "sha256:$hash"; browser_download_url = $good }) }
Expect "download checks out" (Run-Exe $exe @("--verify", "`"$newer`"", "`"$relOk`"")).text '^verified'
Json $relOk @{ tag_name = "v9.0.0"; assets = @(@{ name = "Framesmith-Companion.exe"; size = $size; digest = ("sha256:" + ("0" * 64)); browser_download_url = $good }) }
Expect "wrong SHA-256 rejected" (Run-Exe $exe @("--verify", "`"$newer`"", "`"$relOk`"")).text 'rejected SHA-256'
Json $relOk @{ tag_name = "v9.0.0"; assets = @(@{ name = "Framesmith-Companion.exe"; size = ($size + 1); browser_download_url = $good }) }
Expect "wrong size rejected" (Run-Exe $exe @("--verify", "`"$newer`"", "`"$relOk`"")).text 'rejected size'
Json $relOk @{ tag_name = "v9.0.1"; assets = @(@{ name = "Framesmith-Companion.exe"; size = $size; browser_download_url = $good }) }
Expect "wrong version rejected" (Run-Exe $exe @("--verify", "`"$newer`"", "`"$relOk`"")).text 'rejected it says it''s 9\.0\.0'
$notExe = Join-Path $work "not.exe"
[IO.File]::WriteAllText($notExe, "hello")
Expect "not a program rejected" (Run-Exe $exe @("--verify", "`"$notExe`"", "`"$relOk`"")).text 'rejected not a Windows program'

# 5. the live check (no release yet / offline must come back quietly, never crash)
$x = Run-Exe $exe @("--check")
Expect "live check answers quietly" "$($x.code) $($x.text)" '^0 (none |tag )'
"      live: $($x.text -replace "`n", ' | ')"

# 6. the swap: a running copy installs the newer one over itself, then the newer one cleans up
$app = Join-Path $work "app\Framesmith Companion.exe"
New-Item -ItemType Directory -Force (Split-Path $app) | Out-Null
Copy-Item $exe $app
$incoming = Join-Path $work "app\Framesmith Companion.exe.new"
Copy-Item $newer $incoming
$x = Run-Exe $app @("--install", "`"$incoming`"")
Expect "running copy swaps itself" "$($x.code) $($x.text)" '^0 new copy says 9\.0\.0'
Expect "old copy kept as .old" (Test-Path "$app.old") 'True'
Expect "new copy in place" (Run-Exe $app @("--version")).text.Trim() '^9\.0\.0$'
Expect "cleanup removes .old" (Run-Exe $app @("--cleanup")).text 'removed 1'
Expect ".old is gone" (Test-Path "$app.old") 'False'

"problems: $script:problems"
