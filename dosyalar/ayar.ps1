# Installs the bundled Microsoft game runtimes (Oyun), applies a few Windows settings (Ayar) or restores them (GeriAl).
param([Parameter(Mandatory)][ValidateSet('Oyun', 'Ayar', 'GeriAl')][string]$Islem, [string]$Sid)
$ErrorActionPreference = 'Stop'

$veri = "$env:ProgramData\PC-Bakim"
$yedekDosya = "$veri\yedek.json"
$okSimge = "$env:ProgramData\KisayolOku\bos2.ico"
$adv = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced'
$tema = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Themes\Personalize'
$simgeler = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\HideDesktopIcons\NewStartPanel' # 0 = shown
$baslat = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Start'
$ayarlar = @(
    @('Aramada internet kapalı', 'HKCU:\Software\Policies\Microsoft\Windows\Explorer', 'DisableSearchBoxSuggestions', 'DWord', 1),
    @('Kısayol okları kapalı', 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Explorer\Shell Icons', '29', 'String', "$okSimge,0"),
    @('Animasyonlar kapalı', 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\VisualEffects', 'VisualFXSetting', 'DWord', 3),
    @('', 'HKCU:\Control Panel\Desktop', 'UserPreferencesMask', 'Binary', [byte[]](0x90, 0x12, 0x03, 0x80, 0x10, 0, 0, 0)),
    @('', 'HKCU:\Control Panel\Desktop', 'DragFullWindows', 'String', '0'),
    @('', 'HKCU:\Control Panel\Desktop', 'FontSmoothing', 'String', '2'),
    @('', 'HKCU:\Control Panel\Desktop\WindowMetrics', 'MinAnimate', 'String', '0'),
    @('', $adv, 'TaskbarAnimations', 'DWord', 0),
    @('', $adv, 'ListviewAlphaSelect', 'DWord', 0),
    @('', $adv, 'ListviewShadow', 'DWord', 0),
    @('', $adv, 'IconsOnly', 'DWord', 0),
    @('', 'HKCU:\Software\Microsoft\Windows\DWM', 'EnableAeroPeek', 'DWord', 0),
    @('Saydamlık kapalı', $tema, 'EnableTransparency', 'DWord', 0),
    @('Oyun modu açık', 'HKCU:\Software\Microsoft\GameBar', 'AutoGameModeEnabled', 'DWord', 1),
    @('GPU zamanlaması açık', 'HKLM:\SYSTEM\CurrentControlSet\Control\GraphicsDrivers', 'HwSchMode', 'DWord', 2),
    @('Görev çubuğunda sağ tıkla "Görevi sonlandır" açık', "$adv\TaskbarDeveloperSettings", 'TaskbarEndTask', 'DWord', 1),
    @('Masaüstünde Bu Bilgisayar, kullanıcı klasörü, Geri Dönüşüm Kutusu ve Denetim Masası', $simgeler, '{20D04FE0-3AEA-1069-A2D8-08002B30309D}', 'DWord', 0),
    @('', $simgeler, '{59031a47-3f72-44a7-89c5-5595fe6b30ee}', 'DWord', 0),
    @('', $simgeler, '{645FF040-5081-101B-9F08-00AA002F954E}', 'DWord', 0),
    @('', $simgeler, '{5399E694-6CE5-4D6C-8FCE-1D8870FDCBA0}', 'DWord', 0),
    @('Başlat menüsü sade: "En son" ve telefon bölmesi kapalı, kategori görünümü, altta sadece Ayarlar', $baslat, 'AllAppsViewMode', 'DWord', 0),
    @('', $baslat, 'ShowRecentList', 'DWord', 0),
    @('', $adv, 'Start_TrackDocs', 'DWord', 0),
    @('', $adv, 'Start_IrisRecommendations', 'DWord', 0),
    @('', "$baslat\Companions\Microsoft.YourPhone_8wekyb3d8bbwe", 'IsEnabled', 'DWord', 0),
    @('', $baslat, 'VisiblePlaces', 'Binary', [Convert]::FromBase64String('hghzUqpRQ0Kfeyd2WEZZ1A=='))
)
$oyunlar = @(
    @('Visual C++ 2005', 'vc2005', '/Q'), @('Visual C++ 2008', 'vc2008', '/qn /norestart'), @('Visual C++ 2010', 'vc2010', '/quiet /norestart'),
    @('Visual C++ 2012', 'vc2012', '/install /quiet /norestart'), @('Visual C++ 2013', 'vc2013', '/install /quiet /norestart'), @('Visual C++ 2015-2026', 'vc14', '/install /quiet /norestart')
) | ForEach-Object { foreach ($m in 'x86', 'x64') { , @("$($_[0]) ($m)", "$($_[1])-$m.exe", $_[2]) } }
$oyunlar += , @('.NET Desktop 8', 'dotnet8-x64.exe', '/install /quiet /norestart')
$oyunlar += , @('.NET Desktop 10', 'dotnet10-x64.exe', '/install /quiet /norestart')

# Microsoft's own addresses and the SHA-256 each file must have; used when the package comes without the oyun folder.
$kaynak = @{
    'vc2005-x86.exe' = @('https://download.microsoft.com/download/8/B/4/8B42259F-5D70-43F4-AC2E-4B208FD8D66A/vcredist_x86.EXE', '8648C5FC29C44B9112FE52F9A33F80E7FC42D10F3B5B42B2121542A13E44ADFD')
    'vc2005-x64.exe' = @('https://download.microsoft.com/download/8/B/4/8B42259F-5D70-43F4-AC2E-4B208FD8D66A/vcredist_x64.EXE', '4487570BD86E2E1AAC29DB2A1D0A91EB63361FCAAC570808EB327CD4E0E2240D')
    'vc2008-x86.exe' = @('https://download.microsoft.com/download/5/D/8/5D8C65CB-C849-4025-8E95-C3966CAFD8AE/vcredist_x86.exe', '8742BCBF24EF328A72D2A27B693CC7071E38D3BB4B9B44DEC42AA3D2C8D61D92')
    'vc2008-x64.exe' = @('https://download.microsoft.com/download/5/D/8/5D8C65CB-C849-4025-8E95-C3966CAFD8AE/vcredist_x64.exe', 'C5E273A4A16AB4D5471E91C7477719A2F45DDADB76C7F98A38FA5074A6838654')
    'vc2010-x86.exe' = @('https://download.microsoft.com/download/1/6/5/165255E7-1014-4D0A-B094-B6A430A6BFFC/vcredist_x86.exe', '99DCE3C841CC6028560830F7866C9CE2928C98CF3256892EF8E6CF755147B0D8')
    'vc2010-x64.exe' = @('https://download.microsoft.com/download/1/6/5/165255E7-1014-4D0A-B094-B6A430A6BFFC/vcredist_x64.exe', 'F3B7A76D84D23F91957AA18456A14B4E90609E4CE8194C5653384ED38DADA6F3')
    'vc2012-x86.exe' = @('https://download.microsoft.com/download/1/6/B/16B06F60-3B20-4FF2-B699-5E9B7962F9AE/VSU_4/vcredist_x86.exe', 'B924AD8062EAF4E70437C8BE50FA612162795FF0839479546CE907FFA8D6E386')
    'vc2012-x64.exe' = @('https://download.microsoft.com/download/1/6/B/16B06F60-3B20-4FF2-B699-5E9B7962F9AE/VSU_4/vcredist_x64.exe', '681BE3E5BA9FD3DA02C09D7E565ADFA078640ED66A0D58583EFAD2C1E3CC4064')
    'vc2013-x86.exe' = @('https://download.visualstudio.microsoft.com/download/pr/10912113/5da66ddebb0ad32ebd4b922fd82e8e25/vcredist_x86.exe', '53B605D1100AB0A88B867447BBF9274B5938125024BA01F5105A9E178A3DCDBD')
    'vc2013-x64.exe' = @('https://download.visualstudio.microsoft.com/download/pr/10912041/cee5d6bca2ddbcd039da727bf4acb48a/vcredist_x64.exe', 'A4BBA7701E355AE29C403431F871A537897C363E215CAFE706615E270984F17C')
    'vc14-x86.exe' = @('https://download.visualstudio.microsoft.com/download/pr/78d061c5-9ef3-42ab-98ed-3309d1095dc4/7B0117E6E20E9E349029C000A8A2715A52CF37C15B6BB697B2908E8BC7066CDF/VC_redist.x86.exe', '7B0117E6E20E9E349029C000A8A2715A52CF37C15B6BB697B2908E8BC7066CDF')
    'vc14-x64.exe' = @('https://download.visualstudio.microsoft.com/download/pr/78d061c5-9ef3-42ab-98ed-3309d1095dc4/9C02C9ED120F671B900E6B9471D890E3B2414117A7E53F4AE2E855466FA2B7C9/VC_redist.x64.exe', '9C02C9ED120F671B900E6B9471D890E3B2414117A7E53F4AE2E855466FA2B7C9')
    'dotnet8-x64.exe' = @('https://download.microsoft.com/download/f5126c7f-c450-4883-a6ac-db5a8625bd16/3a6bc153-80ae-4859-80d1-3f251d2485e0/windowsdesktop-runtime-8.0.34-win-x64.exe', '37AA8A02ACC1973DDD7E3DE993A02007CCEF26B48FA35B09D087FA8AB4602795')
    'dotnet10-x64.exe' = @('https://download.microsoft.com/download/91e2a7be-db21-4df0-be3e-56aa8b96af02/5fe82fec-2fb4-4a85-871a-859550d33f4c/windowsdesktop-runtime-10.0.16-win-x64.exe', 'CB64D47D25E65B95D9A33ACACABC8742BF432DB2CC687E0642765566FC3A3FD3')
    'directx.exe' = @('https://download.microsoft.com/download/8/4/A/84A35BF1-DAFE-4AE8-82AF-AD2AE20B6B14/directx_Jun2010_redist.exe', '053F76DCBB28802E23341B6A787E3B0791C0FA5C8D4D011B1044172DBF89C73B')
}

function Get-Deger($yol, $ad) {
    $k = Get-Item -LiteralPath $yol -EA SilentlyContinue
    if ($k -and $k.GetValueNames() -contains $ad) { return @{ var = $true; tur = "$($k.GetValueKind($ad))"; deger = $k.GetValue($ad, $null, 'DoNotExpandEnvironmentNames') } }
    @{ var = $false }
}
function Set-Deger($yol, $ad, $tur, $deger) {
    if (-not (Test-Path -LiteralPath $yol)) { New-Item -Path $yol -Force | Out-Null }
    if ($tur -eq 'Binary') { $deger = [byte[]]$deger }
    New-ItemProperty -LiteralPath $yol -Name $ad -PropertyType $tur -Value $deger -Force | Out-Null
}
function Restore-Deger($yol, $ad, $eski) {
    if ($eski.var) { Set-Deger $yol $ad $eski.tur $eski.deger }
    elseif ((Get-Deger $yol $ad).var) { Remove-ItemProperty -LiteralPath $yol -Name $ad -Force }
}
function Import-Ekran {
    if ('EkranHz' -as [type]) { return }
    Add-Type -TypeDefinition @"
using System; using System.Collections.Generic; using System.Runtime.InteropServices;
public static class EkranHz {
  [StructLayout(LayoutKind.Sequential, CharSet = CharSet.Unicode)] struct DM {
    [MarshalAs(UnmanagedType.ByValTStr, SizeConst = 32)] public string dev; public short spec, drv, size, extra; public int fields, x, y, orient, fixedOut;
    public short color, duplex, yres, tt, collate; [MarshalAs(UnmanagedType.ByValTStr, SizeConst = 32)] public string form; public short logpix;
    public int bpp, w, h, flags, hz, a, b, c, d, e, f, g, i; }
  [StructLayout(LayoutKind.Sequential, CharSet = CharSet.Unicode)] struct DD { public int cb;
    [MarshalAs(UnmanagedType.ByValTStr, SizeConst = 32)] public string name; [MarshalAs(UnmanagedType.ByValTStr, SizeConst = 128)] public string str; public int state;
    [MarshalAs(UnmanagedType.ByValTStr, SizeConst = 128)] public string id; [MarshalAs(UnmanagedType.ByValTStr, SizeConst = 128)] public string key; }
  [DllImport("user32.dll", CharSet = CharSet.Unicode)] static extern bool EnumDisplayDevicesW(string n, int i, ref DD d, int f);
  [DllImport("user32.dll", CharSet = CharSet.Unicode)] static extern bool EnumDisplaySettingsW(string n, int m, ref DM d);
  [DllImport("user32.dll", CharSet = CharSet.Unicode)] static extern int ChangeDisplaySettingsExW(string n, ref DM d, IntPtr w, int f, IntPtr p);
  static DM Yeni() { DM m = new DM(); m.size = (short)Marshal.SizeOf(typeof(DM)); return m; }
  static DM Simdi(string n) { DM m = Yeni(); if (!EnumDisplaySettingsW(n, -1, ref m)) throw new Exception("ekran okunamadı"); return m; }
  public static string[] Ekranlar() { var l = new List<string>(); for (int i = 0; ; i++) { DD d = new DD(); d.cb = Marshal.SizeOf(typeof(DD));
    if (!EnumDisplayDevicesW(null, i, ref d, 0)) break; if ((d.state & 1) != 0) l.Add(d.name); } return l.ToArray(); }
  public static int Hz(string n) { return Simdi(n).hz; }
  // Highest progressive rate at the resolution in use; the resolution itself never changes.
  public static int EnYuksek(string n) { DM s = Simdi(n); int en = s.hz; DM m = Yeni();
    for (int i = 0; EnumDisplaySettingsW(n, i, ref m); i++) if (m.w == s.w && m.h == s.h && m.bpp == s.bpp && (m.flags & 2) == 0 && m.hz > en) en = m.hz; return en; }
  public static int Ayarla(string n, int hz, bool deneme) { DM s = Simdi(n); s.hz = hz; s.fields = 0x400000 | 0x80000 | 0x100000 | 0x40000;
    int r = ChangeDisplaySettingsExW(n, ref s, IntPtr.Zero, 2, IntPtr.Zero); if (r != 0 || deneme) return r;
    return ChangeDisplaySettingsExW(n, ref s, IntPtr.Zero, 1, IntPtr.Zero); } }
"@
}
function Set-EkranHz($ekran, [int]$hz) {
    if ([EkranHz]::Hz($ekran) -eq $hz) { return "zaten $hz Hz" }
    $k = [EkranHz]::Ayarla($ekran, $hz, $false)
    if ($k -notin 0, 1) { throw "$hz Hz kabul edilmedi (kod $k)" }; "$hz Hz"
}
function Save-Yedek($y) { [IO.File]::WriteAllText($yedekDosya, ($y | ConvertTo-Json -Depth 6), (New-Object Text.UTF8Encoding $true)) }
function Invoke-Adim($ad, [scriptblock]$is) {
    try { $not = & $is | Select-Object -Last 1; Write-Host "  [tamam] $ad$(if ($not) { ": $not" })" -ForegroundColor Green }
    catch { $script:sorun++; Write-Host "  [olmadı] ${ad}: $($_.Exception.Message)" -ForegroundColor Yellow }
}
function Invoke-Kurucu($yol, $arg) {
    $i = Get-AuthenticodeSignature -LiteralPath $yol
    if ($i.Status -ne 'Valid' -or $i.SignerCertificate.Subject -notmatch 'O=Microsoft Corporation,') { throw 'dosya bozuk ya da Microsoft imzalı değil, çalıştırılmadı' }
    $p = Start-Process -FilePath $yol -ArgumentList $arg -PassThru
    $null = $p.Handle # keeps ExitCode readable after the process ends
    if (-not $p.WaitForExit(600000)) { throw '10 dakikada bitmedi' }
    $p.ExitCode
}
function Get-Dosya($ad) {
    $yerel = "$PSScriptRoot\oyun\$ad"
    if (Test-Path -LiteralPath $yerel) { return $yerel }
    $hedef = "$indir\$ad"
    Write-Host "  İndiriliyor: $ad" -ForegroundColor DarkGray
    & "$env:SystemRoot\System32\curl.exe" -sSL --fail --proto '=https' --retry 3 --connect-timeout 20 --speed-limit 1000 --speed-time 60 -o $hedef $kaynak[$ad][0]
    if ($LASTEXITCODE -ne 0) { throw 'indirilemedi, interneti kontrol edip tekrar dene' }
    if ((Get-FileHash -LiteralPath $hedef -Algorithm SHA256).Hash -ne $kaynak[$ad][1]) { Remove-Item -LiteralPath $hedef -Force; throw 'inen dosya beklenenle aynı değil, çalıştırılmadı' }
    $hedef
}
function Install-Oyun {
    foreach ($o in $oyunlar) {
        Invoke-Adim $o[0] {
            switch (Invoke-Kurucu (Get-Dosya $o[1]) $o[2]) {
                0 { 'kuruldu' }
                { $_ -in 1641, 3010 } { 'kuruldu, yeniden başlatınca tamamlanır' }
                { $_ -in 1638, 5100 } { 'zaten var' }
                default { throw "kurulamadı (kod $_)" }
            }
        }
    }
    Invoke-Adim 'DirectX (eski oyunlar)' {
        $d = "$env:SystemRoot\Temp\dx-$([guid]::NewGuid())"; New-Item -ItemType Directory $d | Out-Null
        try {
            $k = Invoke-Kurucu (Get-Dosya 'directx.exe') "/Q /T:`"$d`""
            if ($k -eq 0) { $k = Invoke-Kurucu "$d\DXSETUP.exe" '/silent' }
            if ($k -notin 0, 1641, 3010) { throw "kurulamadı (kod $k)" }; 'kuruldu'
        } finally { Remove-Item $d -Recurse -Force -EA SilentlyContinue }
    }
}
function Start-Oyun {
    Write-Host 'Kurulacaklar: Visual C++ (2005-2026), .NET Desktop 8 ve 10, eski DirectX dosyaları.' -ForegroundColor Cyan
    Write-Host 'Windows ayarlarına ve uygulamalarına dokunulmaz.'
    if (@($kaynak.Keys | Where-Object { -not (Test-Path -LiteralPath "$PSScriptRoot\oyun\$_") })) { Write-Host 'Dosyalar Microsoft''un sitesinden indirilir (yaklaşık 290 MB), kurulunca silinir.' }
    if (-not (Read-Onay 'Başlansın mı?')) { Write-Host 'Vazgeçildi, hiçbir şey yapılmadı.'; return }
    Write-Host "`nBirkaç dakika sürebilir, pencereyi kapatma.`n"
    $script:indir = "$env:SystemRoot\Temp\oyun-$([guid]::NewGuid())"; New-Item -ItemType Directory $indir | Out-Null
    try { Install-Oyun } finally { Remove-Item -LiteralPath $indir -Recurse -Force -EA SilentlyContinue }
    Write-Host "`nBİTTİ. Bilgisayarı yeniden başlat." -ForegroundColor Green
    if ($script:sorun) { Write-Host "$($script:sorun) adım olmadı, sarı satırlara bak." -ForegroundColor Yellow }
}
function Update-Masaustu {
    Get-Process explorer -EA SilentlyContinue | Stop-Process -Force
    for ($i = 0; $i -lt 10; $i++) { Start-Sleep 1; if (Get-Process explorer -EA SilentlyContinue) { return } }
    Start-Process explorer.exe
}
function Read-Onay($soru) { (Read-Host "`n$soru (E/H)").Trim() -match '^[eE]' }

function Start-Ayar {
    # Windows ignores this on cards without support, but there is no reason to write it there.
    if (-not (Get-CimInstance Win32_VideoController | Where-Object Name -match 'NVIDIA|AMD|Radeon')) { $script:ayarlar = @($ayarlar | Where-Object { $_[2] -ne 'HwSchMode' }) }
    # "End task" on the taskbar exists only in Windows 11 22H2 and later.
    if ([Environment]::OSVersion.Version.Build -lt 22621) { $script:ayarlar = @($ayarlar | Where-Object { $_[2] -ne 'TaskbarEndTask' }) }
    # The Start layout is for Windows 11.
    $s = [Environment]::OSVersion.Version.Build
    if ($s -lt 22000) { $script:ayarlar = @($ayarlar | Where-Object { $_[1] -notlike "$baslat*" -and $_[2] -notin 'Start_TrackDocs', 'Start_IrisRecommendations' }) }
    Write-Host 'Yapılacaklar:' -ForegroundColor Cyan
    Write-Host "  - $((($ayarlar | ForEach-Object { $_[0] }) -ne '') -join "`n  - ")"
    Write-Host '  - Ekran, desteklediği en yüksek Hz''e alınır (çözünürlük değişmez)'
    Write-Host '  - Masaüstü yenilenir, açık klasör pencereleri kapanır'
    Write-Host 'Uygulamalara ve dosyalara dokunulmaz. "Ayarlari Geri Al" ile geri alınır.'
    if ((Get-CimInstance Win32_ComputerSystem).PCSystemType -eq 2) { Write-Host "`nDİKKAT: Bu bir dizüstü. Bu ayarlar masaüstü bilgisayar içindir, dizüstünde yapma. H yazıp çık." -ForegroundColor Yellow }
    if (-not (Read-Onay 'Başlansın mı?')) { Write-Host 'Vazgeçildi, hiçbir şey yapılmadı.'; return }
    Write-Host ''
    New-Item -ItemType Directory -Force $veri | Out-Null
    # The first backup is the real "before" state: a second run keeps it and only adds settings that a newer package brought.
    $kayit = @(if (Test-Path $yedekDosya) { (Get-Content $yedekDosya -Raw -Encoding UTF8 | ConvertFrom-Json).kayit })
    $yeni = @($ayarlar | Where-Object { $kayit.id -notcontains "$($_[1])|$($_[2])" } | ForEach-Object { $e = Get-Deger $_[1] $_[2]; $e.id = "$($_[1])|$($_[2])"; [pscustomobject]$e })
    $ekranlar = @(try { Import-Ekran; [EkranHz]::Ekranlar() } catch { $script:sorun++; Write-Host "  [olmadı] Ekran Hz: $($_.Exception.Message)" -ForegroundColor Yellow })
    $yeni += @($ekranlar | Where-Object { $kayit.id -notcontains "EKRAN|$_" } | ForEach-Object { [pscustomobject]@{ id = "EKRAN|$_"; var = $true; tur = 'Hz'; deger = [EkranHz]::Hz($_) } })
    if ($yeni) { Save-Yedek ([pscustomobject]@{ kayit = $kayit + $yeni }) }
    Invoke-Adim 'Simge dosyası' { New-Item -ItemType Directory -Force (Split-Path $okSimge) | Out-Null; Copy-Item "$PSScriptRoot\bos2.ico" $okSimge -Force }
    foreach ($a in $ayarlar) { $ad = if ($a[0]) { $a[0] } else { $a[2] }; Invoke-Adim $ad { Set-Deger $a[1] $a[2] $a[3] $a[4] } }
    foreach ($d in $ekranlar) { Invoke-Adim "Ekran $($d -replace '\D')" { Set-EkranHz $d ([EkranHz]::EnYuksek($d)) } }
    Update-Masaustu
    Write-Host "`nBİTTİ. Bilgisayarı yeniden başlat." -ForegroundColor Green
    if ($script:sorun) { Write-Host "$($script:sorun) adım olmadı, sarı satırlara bak." -ForegroundColor Yellow }
}

function Start-GeriAl {
    if (-not (Test-Path $yedekDosya)) { throw 'Yedek yok. Windows Ayarlari bu bilgisayarda hiç çalıştırılmamış ya da zaten geri alınmış.' }
    $y = Get-Content $yedekDosya -Raw -Encoding UTF8 | ConvertFrom-Json
    Write-Host 'Windows ayarları eski haline döner. Oyun dosyaları ve güncellemeler kalır.' -ForegroundColor Cyan
    if (-not (Read-Onay 'Başlansın mı?')) { Write-Host 'Vazgeçildi, hiçbir şey yapılmadı.'; return }
    Write-Host ''
    # Paths and names come from this script; the backup file only supplies the old values.
    foreach ($a in $ayarlar) {
        $eski = $y.kayit | Where-Object id -eq "$($a[1])|$($a[2])" | Select-Object -First 1
        if ($eski) { $ad = if ($a[0]) { $a[0] } else { $a[2] }; Invoke-Adim "$ad geri alındı" { Restore-Deger $a[1] $a[2] $eski } }
    }
    foreach ($e in @($y.kayit | Where-Object id -like 'EKRAN|*')) {
        $d = $e.id.Substring(6)
        Invoke-Adim "Ekran $($d -replace '\D') geri alındı" { Import-Ekran; if ([EkranHz]::Ekranlar() -notcontains $d) { return 'takılı değil, geçildi' }; Set-EkranHz $d $e.deger }
    }
    if ($script:sorun) { Write-Host "`n$($script:sorun) adım olmadı. Yedek duruyor, yeniden çalıştırabilirsin." -ForegroundColor Yellow }
    else { Remove-Item $yedekDosya -Force }
    Update-Masaustu
    Write-Host "`nBİTTİ. Bilgisayarı yeniden başlat." -ForegroundColor Green
}

$ben = [Security.Principal.WindowsIdentity]::GetCurrent()
if (-not (New-Object Security.Principal.WindowsPrincipal $ben).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
    try { Start-Process powershell.exe -Verb RunAs -ArgumentList "-NoProfile -ExecutionPolicy Bypass -File `"$PSCommandPath`" -Islem $Islem -Sid $($ben.User.Value)" }
    catch { Write-Host 'Yönetici izni verilmedi, hiçbir şey yapılmadı.' -ForegroundColor Red; [void](Read-Host 'Kapatmak için Enter') }
    return
}
$script:sorun = 0
try {
    if (-not [Environment]::Is64BitOperatingSystem) { throw '64 bit Windows gerekir.' }
    if ($Islem -eq 'Oyun') { Start-Oyun; [void](Read-Host "`nKapatmak için Enter"); return }
    if ([Environment]::OSVersion.Version.Build -lt 19041) { throw 'Windows 10 (2004) ya da daha yenisi gerekir.' }
    # Another admin account would get the per-user settings instead of the person who clicked.
    if ($Sid -and $Sid -ne $ben.User.Value) { throw 'Kendi hesabın yönetici değil, ayarlar yanlış hesaba giderdi. Hiçbir şey yapılmadı.' }
    if ($Islem -eq 'Ayar') { Start-Ayar } else { Start-GeriAl }
} catch { Write-Host "HATA: $($_.Exception.Message)" -ForegroundColor Red }
[void](Read-Host "`nKapatmak için Enter")
