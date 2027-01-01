# Checks a Windows 10/11 PC, lists the available updates and installs them after a yes. Never restarts by itself.
param([string]$Sid)
$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'

function Write-Satir($ad, $deger, $iyi = $true) {
    Write-Host ('  {0,-22} {1}' -f $ad, $deger) -ForegroundColor $(if ($iyi) { 'Gray' } else { 'Yellow' })
}
function Invoke-Adim($ad, [scriptblock]$is) {
    try { $not = & $is | Select-Object -Last 1; Write-Host "  [tamam] $ad$(if ($not) { ": $not" })" -ForegroundColor Green }
    catch { $script:sorun++; Write-Host "  [olmadı] ${ad}: $($_.Exception.Message)" -ForegroundColor Yellow }
}
function Read-Onay($soru) { (Read-Host "`n$soru (E/H)").Trim() -match '^[eE]' }
function Test-Yeniden {
    (Test-Path 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Component Based Servicing\RebootPending') -or
    (Test-Path 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\WindowsUpdate\Auto Update\RebootRequired')
}

# Name and driver page of the motherboard maker (of the PC maker for laptops and ready-made PCs).
function Get-Anakart($uretici, $urun, $sistemUretici, $model) {
    $sayfa = @(
        @('Micro-Star|^MSI', 'MSI', 'https://www.msi.com/support/download'), @('ASUS', 'ASUS', 'https://www.asus.com/support/download-center/'),
        @('ASRock', 'ASRock', 'https://www.asrock.com/support/index.asp'), @('Gigabyte', 'Gigabyte', 'https://www.gigabyte.com/Support'),
        @('^HP|Hewlett', 'HP', 'https://support.hp.com/drivers'), @('Lenovo', 'Lenovo', 'https://pcsupport.lenovo.com'),
        @('Dell|Alienware', 'Dell', 'https://www.dell.com/support/home'), @('Acer', 'Acer', 'https://www.acer.com/support')
    )
    foreach ($c in @($sistemUretici, $model), @($uretici, $urun)) {
        $s = $sayfa | Where-Object { $c[0] -match $_[0] } | Select-Object -First 1
        if ($s) {
            # Self-built PCs carry a placeholder or a short board code as the model; the board name is the useful one there.
            $ad = if ($s[1] -in 'MSI', 'ASUS', 'ASRock', 'Gigabyte' -and $urun) { $urun } else { $c[1] }
            return [pscustomobject]@{ ad = "$($s[1]) $($ad -replace "^$($s[1])\s+")"; adres = $s[2]; marka = $s[1] }
        }
    }
    [pscustomobject]@{ ad = "$uretici $urun".Trim(); adres = $null; marka = $null }
}
# Newest BIOS from the maker's own public list: ASUS boards, Lenovo, Dell, some HP. Others have none we may read.
# Returns $null when unsure, so nothing wrong is ever shown. Never updates the BIOS.
function Get-Metin($adres) {
    $r = Invoke-WebRequest $adres -UseBasicParsing -TimeoutSec 10
    [Text.Encoding]::UTF8.GetString($r.RawContentStream.ToArray())
}
function Get-CabMetin($adres) {
    $k = Join-Path ([IO.Path]::GetTempPath()) "bios-$([guid]::NewGuid().ToString('N'))"
    New-Item -ItemType Directory $k | Out-Null
    try {
        Invoke-WebRequest $adres -OutFile "$k\a.cab" -UseBasicParsing -TimeoutSec 15
        & "$env:SystemRoot\System32\expand.exe" "$k\a.cab" "$k\a.xml" | Out-Null
        [IO.File]::ReadAllText("$k\a.xml")
    } finally { Remove-Item -LiteralPath $k -Recurse -Force -EA SilentlyContinue }
}
# Comparable form of a version, with its kind, e.g. 3645, 1.24.0, A22, F.15. $null if unknown.
function Get-SurumNo($s) {
    $s = "$s".Trim()
    if ($s -match '^\d{1,6}$') { return [pscustomobject]@{ tur = 'sayi'; no = [version]"$([int]$s).0" } }
    if ($s -match '^([AF])\.?(\d{1,3})$') { return [pscustomobject]@{ tur = $Matches[1]; no = [version]"$([int]$Matches[2]).0" } }
    if ($s -match '(?:^|\s)(\d+(?:\.\d+){1,3})$') { return [pscustomobject]@{ tur = 'nokta'; no = [version]$Matches[1] } }
}
function Get-SonBios($marka, $urun, $model, $sku, $surum, [bool]$dizustu) {
    $liste = @()
    switch ($marka) {
        'ASUS' {
            if ($dizustu -or -not $urun) { return }
            $j = Get-Metin "https://www.asus.com/support/api/product.asmx/GetPDBIOS?website=global&model=$([uri]::EscapeDataString($urun))" | ConvertFrom-Json
            $liste = @($j.Result.Obj | Where-Object { $_.Name -eq 'BIOS' } | ForEach-Object { $_.Files } | Where-Object { $_.IsRelease -eq '1' } | ForEach-Object { $_.Version })
        }
        'Dell' {
            if ($sku -notmatch '^[0-9A-Fa-f]{4}$') { return }
            $g = [regex]::Matches((Get-CabMetin 'https://downloads.dell.com/catalog/CatalogIndexPC.cab'), '(?s)<GroupManifest .*?</GroupManifest>') | Where-Object { $_.Value -match "systemID=`"$sku`"" } | Select-Object -First 1
            if (-not $g -or $g.Value -notmatch 'path="([^"]+\.cab)"') { return }
            $liste = @([regex]::Matches((Get-CabMetin "https://downloads.dell.com/$($Matches[1])"), '(?s)<SoftwareComponent .*?</SoftwareComponent>') | Where-Object { $_.Value -match '<ComponentType value="BIOS"' -and $_.Value -match "systemID=`"$sku`"" } | ForEach-Object { [regex]::Match($_.Value, 'dellVersion="([^"]+)"').Groups[1].Value })
        }
        'HP' {
            if ($urun -notmatch '^[0-9A-Fa-f]{4}$') { return }
            foreach ($w in '11.0.26h2', '11.0.25h2', '11.0.24h2', '11.0.23h2', '10.0.22h2') {
                try { $x = Get-CabMetin "https://hpia.hpcloud.hp.com/ref/$($urun.ToLower())/$($urun.ToLower())_64_$w.cab" } catch { continue }
                $liste = @([regex]::Matches($x, '(?s)<UpdateInfo ColId=.*?</UpdateInfo>') | Where-Object { $_.Value -match '<Category>BIOS - System Firmware' } | ForEach-Object { [regex]::Match($_.Value, '<Version>([^<]+)').Groups[1].Value })
                if ($liste) { break }
            }
        }
        'Lenovo' {
            # Lenovo lists which installed versions a BIOS package replaces, so no version maths is needed.
            if ($model -notmatch '^([0-9A-Z]{4})[0-9A-Z]*$') { return }
            $tip = $Matches[1]
            foreach ($w in '11', '10') {
                try { $x = Get-Metin "https://download.lenovo.com/catalog/${tip}_Win$w.xml" } catch { continue }
                foreach ($p in [regex]::Matches($x, '(?s)<location>([^<]+)</location>\s*<category>BIOS')) {
                    $b = Get-Metin $p.Groups[1].Value
                    $ad = [regex]::Match($b, '<Package [^>]*?\sversion="([^"]+)"').Groups[1].Value
                    $kurulu = [regex]::Match($b, '(?s)<DetectInstall>.*?</DetectInstall>').Value
                    $eskiler = [regex]::Match($b, '(?s)<Dependencies>.*?</Dependencies>').Value
                    if ([regex]::Matches($kurulu, '<Level>([^<]+)') | Where-Object { $surum -like $_.Groups[1].Value }) { return [pscustomobject]@{ var = $false; son = $ad } }
                    if ([regex]::Matches($eskiler, '<Level>([^<]+)') | Where-Object { $surum -like $_.Groups[1].Value }) { return [pscustomobject]@{ var = $true; son = $ad } }
                }
            }
            return
        }
    }
    $bu = Get-SurumNo $surum
    if (-not $bu) { return }
    $son = $liste | ForEach-Object { $n = Get-SurumNo $_; if ($n -and $n.tur -eq $bu.tur) { [pscustomobject]@{ ad = $_; no = $n.no } } } | Sort-Object no | Select-Object -Last 1
    if ($son) { [pscustomobject]@{ var = $son.no -gt $bu.no; son = $son.ad } }
}
function Get-BiosYazi($surum, $tarih, $adres, $son) {
    $yazi = "$surum"
    if ($tarih -and $tarih.Year -ge 2005 -and $tarih -le (Get-Date).AddDays(2)) { $yazi += " ($($tarih.ToString('dd.MM.yyyy')))" }
    if ($son -and -not $son.var) { return "$yazi, güncel" }
    if ($son) { $yazi += ", güncelleme var: $($son.son)" }
    if ($adres) { $yazi += ", güncelleme sayfası: $adres" }
    $yazi
}
function Get-SorunluAygit { @(Get-CimInstance Win32_PnPEntity -Filter 'ConfigManagerErrorCode<>0 AND ConfigManagerErrorCode<>22 AND ConfigManagerErrorCode<>45') }
# Hardware IDs of devices that do not work, or whose sound, network or Bluetooth still runs on Windows' own basic driver.
function Get-EksikKimlik {
    $basit = @(Get-CimInstance Win32_PnPSignedDriver | Where-Object { $_.DeviceClass -in 'NET', 'MEDIA', 'BLUETOOTH' -and $_.DeviceID -match '^(PCI|USB|HDAUDIO)\\' -and $_.DriverProviderName -eq 'Microsoft' } | ForEach-Object { $_.DeviceID })
    $aygit = @(Get-SorunluAygit) + @(if ($basit) { Get-CimInstance Win32_PnPEntity | Where-Object { $basit -contains $_.DeviceID } })
    $aygit | ForEach-Object { $_.HardwareID; $_.CompatibleID } | Where-Object { $_ } | Select-Object -Unique
}
function Show-Durum {
    Write-Host "`n1) BİLGİSAYARIN DURUMU" -ForegroundColor Cyan
    $os = Get-CimInstance Win32_OperatingSystem
    Write-Satir 'Windows' "$($os.Caption) ($($os.BuildNumber))" ([int]$os.BuildNumber -ge 22000)
    if ([int]$os.BuildNumber -lt 22000) { Write-Host '    Windows 10 desteği Ekim 2025te bitti, ek destek yoksa güvenlik güncellemesi gelmez.' }
    $k = Get-CimInstance Win32_BaseBoard; $c = Get-CimInstance Win32_ComputerSystem
    $script:anakart = Get-Anakart $k.Manufacturer $k.Product $c.Manufacturer $c.Model
    Write-Satir 'Anakart / model' $script:anakart.ad
    $b = Get-CimInstance Win32_BIOS; $son = $null
    try {
        $kart = Get-CimInstance Win32_BaseBoard; $pc = Get-CimInstance Win32_ComputerSystem
        $son = Get-SonBios $script:anakart.marka $kart.Product $pc.Model $pc.SystemSKUNumber $b.SMBIOSBIOSVersion ([bool](Get-CimInstance Win32_Battery))
    } catch { }
    Write-Satir 'BIOS' (Get-BiosYazi $b.SMBIOSBIOSVersion $b.ReleaseDate $script:anakart.adres $son) (-not ($son -and $son.var))
    Write-Satir 'İşlemci' (@(Get-CimInstance Win32_Processor)[0].Name.Trim())
    $bosRam = $os.FreePhysicalMemory / $os.TotalVisibleMemorySize
    Write-Satir 'RAM' ('{0:N0} GB, %{1:N0} boş' -f ($os.TotalVisibleMemorySize / 1MB), ($bosRam * 100)) ($bosRam -gt 0.1)
    foreach ($g in Get-CimInstance Win32_VideoController | Where-Object { $_.PNPDeviceID -like 'PCI\*' }) {
        Write-Satir 'Ekran kartı' "$($g.Name), sürücü tarihi $(if ($g.DriverDate) { $g.DriverDate.ToString('dd.MM.yyyy') } else { 'bilinmiyor' })"
    }
    foreach ($d in Get-CimInstance Win32_LogicalDisk -Filter 'DriveType=3' | Where-Object Size) {
        $oran = $d.FreeSpace / $d.Size
        Write-Satir "Disk $($d.DeviceID)" ('{0:N0} GB boş / {1:N0} GB' -f ($d.FreeSpace / 1GB), ($d.Size / 1GB)) ($oran -gt 0.1)
    }
    try { foreach ($d in Get-PhysicalDisk) { Write-Satir 'Disk sağlığı' "$($d.FriendlyName): $(if ("$($d.HealthStatus)" -eq 'Healthy') { 'iyi' } else { "$($d.HealthStatus), YEDEK AL" })" ("$($d.HealthStatus)" -eq 'Healthy') } }
    catch { Write-Satir 'Disk sağlığı' 'okunamadı' }
    try {
        $av = @(Get-CimInstance -Namespace root/SecurityCenter2 -ClassName AntiVirusProduct)
        # Bits 12-15 of productState are 1 while the product is protecting.
        $acik = @($av | Where-Object { ($_.productState -band 0xF000) -eq 0x1000 })
        Write-Satir 'Virüs koruması' $(if ($acik) { "$(($acik.displayName | Select-Object -Unique) -join ', ') açık" } else { 'KAPALI' }) ([bool]$acik)
    } catch { Write-Satir 'Virüs koruması' 'okunamadı' }
    $aygit = @(Get-SorunluAygit)
    Write-Satir 'Sorunlu aygıt' $(if ($aygit) { ($aygit | ForEach-Object { if ($_.Name) { $_.Name } else { 'bilinmeyen aygıt' } }) -join ', ' } else { 'yok' }) (-not $aygit)
    $script:pil = [bool](Get-CimInstance Win32_Battery | Where-Object BatteryStatus -eq 1)
    if ($script:pil) { Write-Satir 'Güç' 'pilde çalışıyor, güncellemeden önce şarja tak' $false }
    if (Test-Yeniden) { Write-Satir 'Yeniden başlatma' 'eski bir güncelleme için bekliyor' $false }
}

function Get-Kurulu($desen) {
    Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*', 'HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\*' -EA SilentlyContinue |
        Where-Object { $_.PSObject.Properties['DisplayName'] -and $_.DisplayName -match $desen } | Select-Object -First 1
}
# Finds the newest GeForce driver on NVIDIA's own lookup service, by card name.
function Find-Nvidia($ad, [bool]$dizustu) {
    $api = 'https://www.nvidia.com/Download/API/lookupValueSearch.aspx?TypeID='
    $seri = @{}; ([xml](Invoke-WebRequest -UseBasicParsing -TimeoutSec 30 "${api}2").Content).LookupValueSearch.LookupValues.LookupValue | ForEach-Object { $seri["$($_.Value)"] = $_.Name }
    $liste = @(([xml](Invoke-WebRequest -UseBasicParsing -TimeoutSec 30 "${api}3").Content).LookupValueSearch.LookupValues.LookupValue)
    $sade = ($ad -replace '^NVIDIA\s+').Trim()
    $uygun = @()
    foreach ($n in $sade, ($sade -replace '\s+\d+\s?GB$'), ($sade -replace '\s+with Max-Q Design$')) {
        $uygun = @($liste | Where-Object { ($_.Name -replace '^NVIDIA\s+').Trim() -eq $n }); if ($uygun) { break }
    }
    if (-not $uygun) { throw 'NVIDIA listesinde bulunamadı' }
    $sec = @($uygun | Where-Object { ($seri["$($_.ParentID)"] -match 'Notebook') -eq $dizustu }) + $uygun | Select-Object -First 1
    $os = if ([Environment]::OSVersion.Version.Build -ge 22000) { 135 } else { 57 }
    $r = Invoke-RestMethod -TimeoutSec 30 "https://gfwsl.geforce.com/services_toolkit/services/com/nvidia/services/AjaxDriverService.php?func=DriverManualLookup&psid=$($sec.ParentID)&pfid=$($sec.Value)&osID=$os&languageCode=1033&beta=0&isWHQL=1&dltype=-1&dch=1&upCRD=0&qnf=0&sort1=0&numberOfResults=1"
    $d = @($r.IDS)[0].downloadInfo
    if ("$($d.DownloadURL)" -notmatch '^https://[a-z.]+\.download\.nvidia\.com/.+\.exe$') { throw 'bu kart için sürücü bulunamadı' }
    [pscustomobject]@{ surum = "$($d.Version)"; adres = "$($d.DownloadURL)"; boyut = "$($d.DownloadURLFileSize)" }
}
# 32.0.16.2147 -> 62147, the same digits as NVIDIA's own 621.47
function Get-NvidiaNo($surum) { $s = "$surum" -replace '\D'; if ($s.Length -ge 5) { [int]$s.Substring($s.Length - 5) } else { 0 } }
function Find-Amd {
    $s = (Invoke-WebRequest -UseBasicParsing -TimeoutSec 30 -UserAgent 'Mozilla/5.0 (Windows NT 10.0; Win64; x64)' 'https://www.amd.com/en/support/download/drivers.html').Content
    $m = [regex]::Match($s, 'https://drivers\.amd\.com/[^"''\s<>]+?edition-(\d+\.\d+\.\d+)-minimalsetup[^"''\s<>]*\.exe')
    if (-not $m.Success) { throw 'AMD sayfasında kurucu bulunamadı' }
    [pscustomobject]@{ surum = $m.Groups[1].Value; adres = $m.Value }
}
# Reads the hardware of this PC and decides which maker's driver is missing or old. Installs nothing.
function Get-SurucuPlani($kartlar, $islemci, [bool]$dizustu) {
    foreach ($k in @($kartlar | Where-Object { $_.PNPDeviceID -like 'PCI\VEN_10DE*' })) {
        if ($k.Name -notmatch 'GeForce') { [pscustomobject]@{ tur = 'Bilgi'; yazi = "NVIDIA kart ($($k.Name)): otomatik kurulmaz, yeniden başlatıp 1'i tekrar çalıştır ya da nvidia.com'dan kur" }; continue }
        try {
            $n = Find-Nvidia $k.Name $dizustu
            if ((Get-NvidiaNo $k.DriverVersion) -ge [int]($n.surum -replace '\D')) { [pscustomobject]@{ tur = 'Bilgi'; yazi = "$($k.Name): sürücü güncel ($($n.surum))" } }
            else { [pscustomobject]@{ tur = 'Nvidia'; yazi = "$($k.Name): NVIDIA $($n.surum) ($($n.boyut)) kurulacak"; adres = $n.adres; no = [int]($n.surum -replace '\D') }; break }
        } catch { [pscustomobject]@{ tur = 'Bilgi'; yazi = "$($k.Name): $($_.Exception.Message), nvidia.com'dan kur" } }
    }
    $amdKart = [bool]@($kartlar | Where-Object { $_.PNPDeviceID -like 'PCI\VEN_1002*' })
    if ($amdKart -or $islemci -match 'Ryzen') {
        $ne = if ($amdKart) { 'AMD ekran kartı' } else { 'AMD chipset' }
        try {
            $a = Find-Amd
            $var = Get-Kurulu $(if ($amdKart) { '^AMD Software' } else { '^AMD.Chipset' })
            $guncel = $var -and (-not $amdKart -or ("$($var.DisplayVersion)" -match '^\d+\.\d+\.\d+' -and [version]$Matches[0] -ge [version]$a.surum))
            if ($guncel) { [pscustomobject]@{ tur = 'Bilgi'; yazi = "${ne}: sürücü kurulu ($($var.DisplayVersion))" } }
            else { [pscustomobject]@{ tur = 'Amd'; yazi = "${ne}: AMD'nin kurucusu indirilip açılacak, Install'a sen basacaksın"; adres = $a.adres } }
        } catch { [pscustomobject]@{ tur = 'Bilgi'; yazi = "${ne}: $($_.Exception.Message), amd.com'dan kur" } }
    }
    if ($islemci -match 'Intel' -or @($kartlar | Where-Object { $_.PNPDeviceID -like 'PCI\VEN_8086*' })) {
        if (Get-Kurulu 'Intel.*Driver & Support Assistant') { [pscustomobject]@{ tur = 'Bilgi'; yazi = 'Intel: sürücü yardımcısı kurulu, saatin yanındaki simgesinden bak' } }
        else { [pscustomobject]@{ tur = 'Intel'; yazi = 'Intel: sürücü yardımcısı kurulacak, eksikleri açılan sayfada gösterir' } }
    }
}
function Get-Parcalar {
    @{ kart = @(Get-CimInstance Win32_VideoController); islemci = @(Get-CimInstance Win32_Processor)[0].Name; dizustu = [bool](Get-CimInstance Win32_Battery) }
}
function Test-Imza($yol, $firma) {
    $i = Get-AuthenticodeSignature -LiteralPath $yol
    if ($i.Status -ne 'Valid' -or $i.SignerCertificate.Subject -notmatch "O=`"?$firma") { throw 'dosya bozuk ya da üreticinin imzası yok, çalıştırılmadı' }
}
function Install-Surucu($s) {
    $d = "$env:SystemRoot\Temp\surucu-$([guid]::NewGuid())"; New-Item -ItemType Directory $d | Out-Null
    $sil = $true
    try {
        switch ($s.tur) {
            'Nvidia' {
                if ((Get-PSDrive $env:SystemDrive[0]).Free -lt 6GB) { throw 'en az 6 GB boş yer gerekir' }
                Write-Host '  NVIDIA sürücüsü iniyor, internete göre uzun sürebilir. Kurulurken ekran birkaç kez kararabilir.'
                Start-BitsTransfer -Source $s.adres -Destination "$d\nvidia.exe"
                Test-Imza "$d\nvidia.exe" 'NVIDIA Corporation'
                $p = Start-Process "$d\nvidia.exe" -ArgumentList '-s -noreboot' -PassThru; $null = $p.Handle
                if (-not $p.WaitForExit(1800000)) { $sil = $false; throw '30 dakikada bitmedi' }
                # A failed extra (FrameView, NVIDIA App) makes the whole setup return an error although the display driver is in place.
                $ek = $p.ExitCode -notin 0, 1
                if ($ek) {
                    $kurulu = Get-CimInstance Win32_VideoController | Where-Object { $_.PNPDeviceID -like 'PCI\VEN_10DE*' } | ForEach-Object { Get-NvidiaNo $_.DriverVersion } | Sort-Object -Descending | Select-Object -First 1
                    if ($kurulu -lt $s.no) { throw "kurulamadı (kod $($p.ExitCode))" }
                    Get-Service NvContainerLocalSystem -EA SilentlyContinue | Where-Object { $_.Status -eq 'Stopped' -and "$($_.StartType)" -eq 'Automatic' } | Start-Service -EA SilentlyContinue
                }
                $script:yeniden = $true
                if ($ek) { "ekran sürücüsü kuruldu, yeniden başlat. NVIDIA'nın ek parçalarından biri kurulamadı, gerekirse NVIDIA App'i nvidia.com'dan kur" } else { 'kuruldu, yeniden başlat' }
            }
            'Amd' {
                # AMD serves the file only to visitors coming from its own page.
                Invoke-WebRequest -UseBasicParsing -Uri $s.adres -OutFile "$d\amd.exe" -Headers @{ Referer = 'https://www.amd.com/en/support/download/drivers.html' } -UserAgent 'Mozilla/5.0 (Windows NT 10.0; Win64; x64)'
                Test-Imza "$d\amd.exe" 'Advanced Micro Devices'
                Start-Process "$d\amd.exe"; $sil = $false
                'kurucu açıldı, o pencerede Install''a bas'
            }
            'Intel' {
                if (-not (Get-Command winget -EA SilentlyContinue)) { throw 'winget yok, intel.com''dan kur' }
                winget install --id Intel.IntelDriverAndSupportAssistant -e --source winget --silent --accept-source-agreements --accept-package-agreements --disable-interactivity | Out-Null
                if ($LASTEXITCODE -ne 0) { throw 'yardımcı kurulamadı, intel.com''dan kur' }
                # Through Explorer, so the browser does not run as administrator.
                Start-Process explorer.exe 'https://www.intel.com/content/www/us/en/support/intel-driver-support-assistant.html'
                'yardımcı kuruldu, açılan sayfada eksik sürücüleri kur'
            }
        }
    } finally { if ($sil) { Remove-Item $d -Recurse -Force -EA SilentlyContinue } }
}

# The maker's own app for this PC's parts, if it is missing. Get = how to see that it is installed.
function Get-UygulamaPlani($kartlar, $marka, [bool]$dizustu) {
    $liste = @()
    if (@($kartlar | Where-Object { $_.PNPDeviceID -like 'PCI\VEN_10DE*' })) { $liste += , @('NVIDIA App', 'msstore', 'XP8CLZL93F5Z4P', '^NVIDIA App \d', '') }
    switch ($marka) {
        'MSI' { $liste += , @('MSI Center', 'msstore', '9NVMNJCR03XV', '^MSI Center( S| Pro)?$', 'MSICenter') }
        'Lenovo' { $liste += , @('Lenovo Vantage', 'msstore', '9WZDNCRFJ4MV', '^Lenovo Vantage$', 'LenovoCompanion|LenovoSettingsforEnterprise') }
        'HP' { $liste += , @('HP Support Assistant', 'winget', 'HP.SupportAssistant', 'HP Support Assistant', 'HPSupportAssistant') }
        'Dell' { $liste += , @('Dell SupportAssist', 'msstore', 'XPDCCXDN26VNBT', 'SupportAssist', 'DellSupportAssist') }
        'ASUS' { if ($dizustu) { $liste += , @('MyASUS', 'msstore', '9N7R5S6B0ZZH', '^MyASUS', 'ASUSPCAssistant') } else { $liste += , @('Armoury Crate', 'sayfa', '', 'Armoury Crate', 'ArmouryCrate') } }
        'Gigabyte' { $liste += , @('GIGABYTE Control Center', 'sayfa', '', 'GIGABYTE Control Center|^GCC', '') }
    }
    foreach ($u in $liste) { $p = [pscustomobject]@{ ad = $u[0]; kaynak = $u[1]; kimlik = $u[2]; program = $u[3]; paket = $u[4] }; if (-not (Test-Uygulama $p)) { $p } }
}
function Test-Uygulama($u) { [bool](Get-Kurulu $u.program) -or ($u.paket -and [bool](Get-AppxPackage | Where-Object Name -match $u.paket)) }
function Install-Uygulama($u) {
    if (Test-Uygulama $u) { return 'sürücüyle birlikte geldi' }
    if ($u.kaynak -eq 'sayfa') { Start-Process explorer.exe $script:anakart.adres; return "otomatik kurulamıyor, açılan sayfada modelini ara: $($script:anakart.ad)" }
    if (-not (Get-Command winget -EA SilentlyContinue)) { throw 'winget yok, Microsoft Store''dan kur' }
    winget install --id $u.kimlik -e --source $u.kaynak --silent --accept-source-agreements --accept-package-agreements --disable-interactivity | Out-Null
    if ($LASTEXITCODE -ne 0) { throw ('kurulamadı (kod 0x{0:X8}), Microsoft Store''dan ya da markanın sitesinden kur' -f $LASTEXITCODE) }
    'kuruldu'
}

function Get-WinGuncelleme {
    $script:oturum = New-Object -ComObject Microsoft.Update.Session
    # BrowseOnly=0 leaves out optional and preview updates.
    $r = $script:oturum.CreateUpdateSearcher().Search('IsInstalled=0 and IsHidden=0 and BrowseOnly=0')
    foreach ($u in $r.Updates) { $u }
    # Optional drivers are taken only for devices without a working driver of their maker.
    $bozuk = @(Get-EksikKimlik)
    if ($bozuk) { foreach ($u in $script:oturum.CreateUpdateSearcher().Search("IsInstalled=0 and IsHidden=0 and Type='Driver' and BrowseOnly=1").Updates) { if ($bozuk -contains $u.DriverHardwareID) { $u } } }
}
function Install-WinGuncelleme($u) {
    if (-not $u.EulaAccepted) { $u.AcceptEula() }
    $k = New-Object -ComObject Microsoft.Update.UpdateColl; [void]$k.Add($u)
    if (-not $u.IsDownloaded) {
        $i = $script:oturum.CreateUpdateDownloader(); $i.Updates = $k
        if ($i.Download().ResultCode -notin 2, 3) { throw 'indirilemedi' }
    }
    $i = $script:oturum.CreateUpdateInstaller(); $i.Updates = $k
    $s = $i.Install()
    if ($s.ResultCode -notin 2, 3) { throw ('kurulamadı (kod 0x{0:X8})' -f $s.GetUpdateResult(0).HResult) }
    if ($s.RebootRequired) { $script:yeniden = $true; 'yeniden başlatınca tamamlanır' }
}

# Programs winget lists as old but never updates (their own numbering differs). One "id|new version" per line.
$atlaDosya = "$env:ProgramData\PC-Bakim\guncellenmeyen.txt"
function Read-WingetTablo($satirlar) {
    $s = @($satirlar | ForEach-Object { "$_" }); $k = $null
    for ($i = 0; $i -lt $s.Count; $i++) {
        if ($i + 1 -lt $s.Count -and $s[$i + 1] -match '^-{10,}\s*$') { $k = @([regex]::Matches(($s[$i] -replace '^.*\r'), '\S+') | ForEach-Object Index); $i++; continue }
        if (-not $k -or $k.Count -lt 4 -or $s[$i].Length -le $k[3]) { continue }
        $id = $s[$i].Substring($k[1], $k[2] - $k[1]).Trim()
        if (-not $id -or $id -match '\s') { continue }
        $yeni = ($s[$i].Substring($k[3]).Trim() -split '\s+')[0]
        [pscustomobject]@{ ad = $s[$i].Substring(0, $k[1]).Trim(); eski = $s[$i].Substring($k[2], $k[3] - $k[2]).Trim(); yeni = $yeni; id = "$id|$yeni" }
    }
}
function Get-ProgramListe {
    $c = @(winget upgrade --source winget --accept-source-agreements --disable-interactivity)
    if ($LASTEXITCODE -eq 0) { Read-WingetTablo $c }
}
function Start-Guncelle {
    Write-Host 'PC KONTROL VE GÜNCELLEME' -ForegroundColor Cyan
    Show-Durum

    Write-Host "`n2) GÜNCELLEMELER ARANIYOR (birkaç dakika sürebilir)" -ForegroundColor Cyan
    $win = @()
    try { $win = @(Get-WinGuncelleme); Write-Host "  Windows Update: $($win.Count) güncelleme"; $win | ForEach-Object { Write-Host "    - $($_.Title)" } }
    catch { $script:sorun++; Write-Host "  Windows Update aranamadı: $($_.Exception.Message)" -ForegroundColor Yellow }
    Write-Host '  Sürücüler (parçalarına göre):'
    $plan = @()
    try { $p = Get-Parcalar; $plan = @(Get-SurucuPlani $p.kart $p.islemci $p.dizustu); $plan | ForEach-Object { Write-Host "    - $($_.yazi)" }; if (-not $plan) { Write-Host '    - tanınan parça yok' } }
    catch { $script:sorun++; Write-Host "    bakılamadı: $($_.Exception.Message)" -ForegroundColor Yellow }
    $uygulama = @()
    try { $uygulama = @(Get-UygulamaPlani $p.kart $script:anakart.marka $p.dizustu) } catch { $script:sorun++; Write-Host "  Marka uygulamalarına bakılamadı: $($_.Exception.Message)" -ForegroundColor Yellow }
    Write-Host "  Marka uygulamaları: $(if ($uygulama) { "$(($uygulama | ForEach-Object { $_.ad }) -join ', ') eksik, ayrıca sorulacak" } else { 'eksik yok' })"
    $winget = [bool](Get-Command winget -EA SilentlyContinue)
    $program = $false
    if ($winget) {
        Write-Host '  Programlar:'
        $atla = @(if (Test-Path -LiteralPath $atlaDosya) { Get-Content -LiteralPath $atlaDosya -Encoding UTF8 })
        $liste = @(Get-ProgramListe); $gecilen = @($liste | Where-Object { $atla -contains $_.id }); $liste = @($liste | Where-Object { $atla -notcontains $_.id })
        $liste | ForEach-Object { Write-Host "    - $($_.ad): $($_.eski) -> $($_.yeni)" }
        if (-not $liste) { Write-Host '    - güncelleme yok' }
        if ($gecilen) { Write-Host "    Geçilen: $(($gecilen | ForEach-Object { $_.ad }) -join ', ') (buradan güncellenemiyor, programın kendisi günceller)" -ForegroundColor DarkGray }
        $program = [bool]$liste
    } else { Write-Host '  Programlar: winget yok, atlanacak. Microsoft Store''dan "Uygulama Yükleyici"yi güncelle.' -ForegroundColor Yellow }

    Write-Host "`nE dersen: listedekiler kurulur, Store uygulamaları ve virüs tanımları da güncellenir."
    Write-Host 'Windows güncellemelerinin, sürücülerin ve programların kullanım şartlarını kabul etmiş olursun.'
    Write-Host 'Açık programlar kapanabilir, önce işini kaydet. Bilgisayar kendiliğinden yeniden başlamaz.' -ForegroundColor Yellow
    if (-not (Read-Onay 'Güncellensin mi?')) { Write-Host 'Vazgeçildi, hiçbir şey değişmedi.'; return }
    if ($uygulama -and -not (Read-Onay "Marka uygulamaları da kurulsun mu? ($(($uygulama | ForEach-Object { $_.ad }) -join ', '))")) { $uygulama = @() }

    Write-Host "`n3) GÜNCELLENİYOR, pencereyi kapatma" -ForegroundColor Cyan
    Invoke-Adim 'Geri yükleme noktası' {
        Enable-ComputerRestore -Drive "$env:SystemDrive\"
        $once = @(Get-ComputerRestorePoint).Count
        Checkpoint-Computer -Description 'PC Guncelle oncesi' -RestorePointType MODIFY_SETTINGS -WarningAction SilentlyContinue
        if (@(Get-ComputerRestorePoint).Count -le $once) { 'yenisi açılmadı, Windows günde bir taneye izin veriyor' }
    }
    if (Get-Command Update-MpSignature -EA SilentlyContinue) {
        Invoke-Adim 'Virüs tanımları' { if ((Get-MpComputerStatus).AntivirusEnabled) { Update-MpSignature } else { 'atlandı, başka antivirüs var' } }
    }
    foreach ($s in @($plan | Where-Object tur -eq 'Nvidia')) { Invoke-Adim 'NVIDIA sürücüsü' { Install-Surucu $s } }
    # Windows Update's older NVIDIA display driver must not replace the one just installed.
    if ($plan | Where-Object tur -eq 'Nvidia') { $win = @($win | Where-Object { -not ($_.DriverClass -eq 'Display' -and "$($_.DriverManufacturer) $($_.Title)" -match 'NVIDIA') }) }
    foreach ($u in $win) { Invoke-Adim $u.Title { Install-WinGuncelleme $u } }
    if ($program) {
        Invoke-Adim 'Programlar' {
            winget upgrade --all --source winget --silent --accept-source-agreements --accept-package-agreements --disable-interactivity | Where-Object { $_ -match '\w{2}' } | ForEach-Object { Write-Host "    $_" }
            if ($LASTEXITCODE -ne 0) { throw 'bazıları güncellenemedi, açıksa kapatıp tekrar dene' }
            # No error, yet still listed: winget has nothing that fits, so it would come back on every run.
            $kaldi = @(Get-ProgramListe | Where-Object { $liste.id -contains $_.id })
            if ($kaldi) {
                New-Item -ItemType Directory -Force (Split-Path $atlaDosya) | Out-Null
                [IO.File]::WriteAllLines($atlaDosya, [string[]]@(@($atla) + @($kaldi.id) | Where-Object { $_ } | Select-Object -Unique), (New-Object Text.UTF8Encoding $true))
                "$(($kaldi | ForEach-Object { $_.ad }) -join ', ') buradan güncellenemiyor, programın kendisi günceller. Bir daha gösterilmeyecek"
            }
        }
    }
    Invoke-Adim 'Store uygulamaları' {
        Get-CimInstance -Namespace root/cimv2/mdm/dmmap -ClassName MDM_EnterpriseModernAppManagement_AppManagement01 | Invoke-CimMethod -MethodName UpdateScanMethod | Out-Null
        'arka planda güncelleniyor'
    }

    foreach ($a in $uygulama) { Invoke-Adim $a.ad { Install-Uygulama $a } }
    # Last, because these two open a window that waits for the user.
    foreach ($s in @($plan | Where-Object tur -in 'Intel', 'Amd')) { Invoke-Adim "$($s.tur) sürücüsü" { Install-Surucu $s } }

    $kalan = @(Get-SorunluAygit)
    if ($kalan -and $script:anakart.adres) {
        Write-Host "`nSürücüsü eksik kalan: $(($kalan | ForEach-Object { if ($_.Name) { $_.Name } else { 'bilinmeyen aygıt' } }) -join ', ')" -ForegroundColor Yellow
        Write-Host "Önce yeniden başlatıp 1'i tekrar çalıştır. Yine çıkarsa açılan sayfada modelini ara: $($script:anakart.ad)"
        # Through Explorer, so the browser does not run as administrator.
        Start-Process explorer.exe $script:anakart.adres
    }

    Write-Host "`nBİTTİ." -ForegroundColor Green
    if ($script:sorun) { Write-Host "$($script:sorun) adım olmadı, sarı satırlara bak." -ForegroundColor Yellow }
    if ($script:yeniden -or (Test-Yeniden)) { Write-Host 'Bilgisayarı yeniden başlat, sonra bir kez daha çalıştır. Yeni güncelleme çıkabilir.' -ForegroundColor Yellow }
}

$ben = [Security.Principal.WindowsIdentity]::GetCurrent()
if (-not (New-Object Security.Principal.WindowsPrincipal $ben).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
    try { Start-Process powershell.exe -Verb RunAs -ArgumentList "-NoProfile -ExecutionPolicy Bypass -File `"$PSCommandPath`" -Sid $($ben.User.Value)" }
    catch { Write-Host 'Yönetici izni verilmedi, hiçbir şey yapılmadı.' -ForegroundColor Red; [void](Read-Host 'Kapatmak için Enter') }
    return
}
$script:sorun = 0; $script:yeniden = $false
try {
    [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12
    [Console]::OutputEncoding = [Text.Encoding]::UTF8 # winget writes UTF-8
    if ([Environment]::OSVersion.Version.Build -lt 17763) { throw 'Windows 10 (1809) ya da daha yenisi gerekir.' }
    if ($Sid -and $Sid -ne $ben.User.Value) { Write-Host 'Not: Başka bir yönetici hesabıyla açıldı, sadece bu hesaba kurulu programlar güncellenmeyebilir.' -ForegroundColor Yellow }
    Start-Guncelle
} catch { Write-Host "HATA: $($_.Exception.Message)" -ForegroundColor Red }
[void](Read-Host "`nKapatmak için Enter")
