# Removes preinstalled Microsoft apps, Copilot, OneDrive and temporary files. Every part asks first.
param([string]$Sid)
$ErrorActionPreference = 'Stop'

$gereksiz = [ordered]@{
    'Microsoft.MicrosoftSolitaireCollection' = 'Solitaire'; 'Microsoft.BingNews' = 'Haberler'; 'Microsoft.News' = 'Haberler'; 'Microsoft.BingWeather' = 'Hava Durumu'
    'Microsoft.BingFinance' = 'Finans'; 'Microsoft.BingSports' = 'Spor'; 'Microsoft.BingFoodAndDrink' = 'Yemek'; 'Microsoft.BingHealthAndFitness' = 'Sağlık'
    'Microsoft.BingTravel' = 'Seyahat'; 'Microsoft.BingTranslator' = 'Çevirmen'; 'Microsoft.3DBuilder' = '3D Builder'; 'Microsoft.Microsoft3DViewer' = '3D Görüntüleyici'
    'Microsoft.Print3D' = 'Print 3D'; 'Microsoft.MixedReality.Portal' = 'Karma Gerçeklik'; 'Microsoft.549981C3F5F10' = 'Cortana'; 'Microsoft.SkypeApp' = 'Skype'
    'Microsoft.ZuneVideo' = 'Filmler ve TV'; 'Microsoft.WindowsMaps' = 'Haritalar'; 'Microsoft.Getstarted' = 'İpuçları'; 'Microsoft.WindowsFeedbackHub' = 'Geri Bildirim Merkezi'
    'Microsoft.Messaging' = 'Mesajlaşma'; 'Microsoft.OneConnect' = 'Mobil Planlar'; 'Microsoft.Office.Sway' = 'Sway'; 'Microsoft.People' = 'Kişiler'
    'Microsoft.XboxApp' = 'Eski Xbox uygulaması'; 'Microsoft.Windows.DevHome' = 'Dev Home'; 'Microsoft.Windows.AIHub' = 'AI Hub'
}
$sorulan = [ordered]@{
    'Clipchamp.Clipchamp' = 'Clipchamp (içindeki video projelerin de silinir)'; 'Microsoft.WindowsAlarms' = 'Saat ve alarm'; 'Microsoft.WindowsSoundRecorder' = 'Ses Kaydedici'
    'Microsoft.Todos' = 'To Do'; 'MSTeams' = 'Teams'; 'MicrosoftTeams' = 'Teams (eski)'; 'MicrosoftCorporationII.QuickAssist' = 'Hızlı Yardım'
    'Microsoft.PowerAutomateDesktop' = 'Power Automate'; 'Microsoft.MicrosoftPowerBIForWindows' = 'Power BI'; 'MicrosoftCorporationII.MicrosoftFamily' = 'Aile'; 'Microsoft.PCManager' = 'PC Manager'
}
$copilot = [ordered]@{ 'Microsoft.Copilot' = 'Copilot'; 'Microsoft.MicrosoftOfficeHub' = 'Microsoft 365 Copilot' }

function Invoke-Adim($ad, [scriptblock]$is) {
    try { $not = & $is | Select-Object -Last 1; Write-Host "  [tamam] $ad$(if ($not) { ": $not" })" -ForegroundColor Green }
    catch { $script:sorun++; Write-Host "  [olmadı] ${ad}: $($_.Exception.Message)" -ForegroundColor Yellow }
}
function Read-Onay($soru) { (Read-Host "`n$soru (E/H)").Trim() -match '^[eE]' }
function Get-Kurulu($liste) { foreach ($id in $liste.Keys) { if (Get-AppxPackage -Name $id | Where-Object { -not $_.NonRemovable }) { [pscustomobject]@{ id = $id; ad = $liste[$id] } } } }
function Remove-Uygulama($u) {
    Invoke-Adim $u.ad {
        $p = @(Get-AppxPackage -Name $u.id)
        # Older Sound Recorder versions keep the recordings inside the app, and removing it would delete them.
        foreach ($k in $p) { if ($u.id -eq 'Microsoft.WindowsSoundRecorder' -and (Get-ChildItem -LiteralPath "$env:LOCALAPPDATA\Packages\$($k.PackageFamilyName)" -Recurse -File -Include *.m4a, *.mp3, *.wav, *.flac, *.wma -EA SilentlyContinue)) { return 'içinde ses kaydın var, silinmedi' } }
        $p | Remove-AppxPackage
        if (Get-AppxPackage -Name $u.id) { throw 'kaldırılamadı' }; 'kaldırıldı'
    }
}
# Uninstalling while an account is linked would make online-only files and backed-up folders look lost.
function Get-OneDriveEngel {
    if (Get-ChildItem 'HKCU:\Software\Microsoft\OneDrive\Accounts' -EA SilentlyContinue | Where-Object { $_.GetValue('UserFolder') }) { return $true }
    $k = Get-Item 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\User Shell Folders'
    [bool](@('Desktop', 'Personal', 'My Pictures' | ForEach-Object { $k.GetValue($_) }) -match '\\OneDrive')
}
function Get-OneDriveKaldir {
    foreach ($k in 'HKCU:\Software', 'HKLM:\SOFTWARE', 'HKLM:\SOFTWARE\WOW6432Node') {
        $s = (Get-ItemProperty "$k\Microsoft\Windows\CurrentVersion\Uninstall\OneDriveSetup.exe" -EA SilentlyContinue).UninstallString
        if ($s -match '^\s*"?(.+?\\OneDriveSetup\.exe)"?\s*(.*)$' -and (Test-Path -LiteralPath $Matches[1])) { return [pscustomobject]@{ yol = $Matches[1]; arg = $Matches[2] } }
    }
}
function Remove-OneDrive($o) {
    Invoke-Adim 'OneDrive' {
        $i = Get-AuthenticodeSignature -LiteralPath $o.yol
        if ($i.Status -ne 'Valid' -or $i.SignerCertificate.Subject -notmatch 'O=Microsoft Corporation,') { throw 'kaldırma dosyası Microsoft imzalı değil, çalıştırılmadı' }
        Get-Process OneDrive -EA SilentlyContinue | Stop-Process -Force
        $p = Start-Process -FilePath $o.yol -ArgumentList $o.arg -PassThru; $null = $p.Handle
        if (-not $p.WaitForExit(300000)) { throw '5 dakikada bitmedi' }
        if (Get-OneDriveKaldir) { throw "kaldırılamadı (kod $($p.ExitCode))" }; 'kaldırıldı'
    }
}
# Everything in the folders except this package. Files in use are skipped later. Links are never followed.
function Get-Gecici($klasor) {
    foreach ($d in Get-ChildItem -LiteralPath $klasor -Force -EA SilentlyContinue) {
        if ($d.Attributes -band [IO.FileAttributes]::ReparsePoint) { continue }
        if ($paket.StartsWith("$($d.FullName)\", 'OrdinalIgnoreCase')) { continue }
        if ($d.PSIsContainer) { Get-Gecici $d.FullName } else { $d }
    }
}
function Remove-BosKlasor($klasor) {
    foreach ($d in Get-ChildItem -LiteralPath $klasor -Directory -Force -EA SilentlyContinue) {
        if ($d.Attributes -band [IO.FileAttributes]::ReparsePoint) { continue }
        Remove-BosKlasor $d.FullName
        try { [IO.Directory]::Delete($d.FullName) } catch {} # fails on purpose when something is still inside
    }
}
function Get-Boyut($bayt) { if ($bayt -ge 1GB) { '{0:n1} GB' -f ($bayt / 1GB) } else { '{0:n0} MB' -f ($bayt / 1MB) } }

function Start-Temizlik {
    Write-Host 'Uygulamaları ve geçici dosyaları temizler. Her bölümü ayrı sorar.' -ForegroundColor Cyan
    Write-Host 'DİKKAT: "4 - Ayarlari Geri Al" silinenleri geri getirmez. Uygulamaları Microsoft Store''dan yeniden kurabilirsin.' -ForegroundColor Yellow
    Write-Host 'Yapışkan Notlar, OneNote, Journal, Posta ve Takvim''e dokunulmaz, içlerinde notların olabilir.'

    $g = @(Get-Kurulu $gereksiz)
    Write-Host "`n1) Gereksiz uygulamalar" -ForegroundColor Cyan
    if (-not $g) { Write-Host '  Yok, zaten temiz.' }
    else { Write-Host "  - $(($g.ad | Select-Object -Unique) -join "`n  - ")"; if (Read-Onay 'Bunların hepsi silinsin mi?') { $g | ForEach-Object { Remove-Uygulama $_ } } else { Write-Host '  Geçildi.' } }

    Write-Host "`n2) Kullanıyor olabileceklerin (tek tek sorulur)" -ForegroundColor Cyan
    $s = @(Get-Kurulu $sorulan)
    if (-not $s) { Write-Host '  Yok.' }
    foreach ($u in $s) { if (Read-Onay "$($u.ad) silinsin mi?") { Remove-Uygulama $u } else { Write-Host '  Geçildi.' } }

    Write-Host "`n3) Copilot" -ForegroundColor Cyan
    $c = @(Get-Kurulu $copilot)
    if (-not $c) { Write-Host '  Yok.' } elseif (Read-Onay "$($c.ad -join ' ve ') silinsin mi?") { $c | ForEach-Object { Remove-Uygulama $_ } } else { Write-Host '  Geçildi.' }

    Write-Host "`n4) OneDrive" -ForegroundColor Cyan
    $o = Get-OneDriveKaldir
    if (-not $o) { Write-Host '  Yok.' }
    elseif (Get-OneDriveEngel) { Write-Host '  Hesabına bağlı ya da klasörlerini yedekliyor. Dosyaların kaybolmuş gibi görünmesin diye dokunulmadı.' -ForegroundColor Yellow }
    elseif (Read-Onay 'OneDrive kaldırılsın mı?') { Remove-OneDrive $o } else { Write-Host '  Geçildi.' }

    Write-Host "`n5) Geçici dosyalar" -ForegroundColor Cyan
    Write-Host '  Bir kurulum yarım kaldıysa ya da yeniden başlatma bekliyorsa önce onu bitir.'
    $dosya = @($gecici | ForEach-Object { Get-Gecici $_ }); $boyut = ($dosya | Measure-Object Length -Sum).Sum
    if (-not $dosya) { Write-Host '  Geçici dosya yok.' }
    elseif (Read-Onay "$($dosya.Count) geçici dosya ($(Get-Boyut $boyut)) silinsin mi? Geri gelmez.") {
        Invoke-Adim 'Geçici dosyalar' {
            $b = 0; $kalan = 0
            foreach ($f in $dosya) { try { $u = $f.Length; if ($f.IsReadOnly) { $f.IsReadOnly = $false }; [IO.File]::Delete($f.FullName); $b += $u } catch { $kalan++ } }
            $gecici | ForEach-Object { Remove-BosKlasor $_ }
            "$(Get-Boyut $b) silindi$(if ($kalan) { ", kullanılan $kalan dosya atlandı" })"
        }
    } else { Write-Host '  Geçildi.' }
    Write-Host "`nBİTTİ." -ForegroundColor Green
    if ($script:sorun) { Write-Host "$($script:sorun) adım olmadı, sarı satırlara bak." -ForegroundColor Yellow }
}

$ben = [Security.Principal.WindowsIdentity]::GetCurrent()
if (-not (New-Object Security.Principal.WindowsPrincipal $ben).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
    try { Start-Process powershell.exe -Verb RunAs -ArgumentList "-NoProfile -ExecutionPolicy Bypass -File `"$PSCommandPath`" -Sid $($ben.User.Value)" }
    catch { Write-Host 'Yönetici izni verilmedi, hiçbir şey yapılmadı.' -ForegroundColor Red; [void](Read-Host 'Kapatmak için Enter') }
    return
}
$script:sorun = 0
try {
    if ([Environment]::OSVersion.Version.Build -lt 19041) { throw 'Windows 10 (2004) ya da daha yenisi gerekir.' }
    # Another admin account would lose its own apps instead of the person who clicked.
    if ($Sid -and $Sid -ne $ben.User.Value) { throw 'Kendi hesabın yönetici değil, yanlış hesabın uygulamaları silinirdi. Hiçbir şey yapılmadı.' }
    $paket = "$((Get-Item -LiteralPath $PSScriptRoot).FullName)\"
    $gecici = @("$env:LOCALAPPDATA\Temp", "$env:SystemRoot\Temp")
    Start-Temizlik
} catch { Write-Host "HATA: $($_.Exception.Message)" -ForegroundColor Red }
[void](Read-Host "`nKapatmak için Enter")