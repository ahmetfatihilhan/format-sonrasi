# Installs a genuine Office edition with Microsoft's own setup tool. It does not activate anything.
param([string]$Secim, [switch]$Deneme)
$ErrorActionPreference = 'Stop'
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
$work = Join-Path $env:TEMP ('office-' + [guid]::NewGuid().ToString('N'))
$surumler = [ordered]@{
    '1' = @{ ad = 'Microsoft 365 (Bireysel / Aile)';     id = 'O365HomePremRetail' }
    '2' = @{ ad = 'Office Ev 2024';                      id = 'Home2024Retail' }
    '3' = @{ ad = 'Office Ev ve İş 2024';                id = 'HomeBusiness2024Retail' }
    '4' = @{ ad = 'Office Professional Plus 2024';       id = 'ProPlus2024Retail' }
    '5' = @{ ad = 'Office Ev ve Öğrenci 2021';           id = 'HomeStudent2021Retail' }
    '6' = @{ ad = 'Office Ev ve İş 2021';                id = 'HomeBusiness2021Retail' }
    '7' = @{ ad = 'Office Professional Plus 2021';       id = 'ProPlus2021Retail' }
    '8' = @{ ad = 'Office LTSC Professional Plus 2024';  id = 'ProPlus2024Volume'; kanal = 'PerpetualVL2024' }
}
function Get-Office {
    Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*', 'HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\*' -EA SilentlyContinue |
        Where-Object DisplayName -match '^Microsoft (Office|365)' | ForEach-Object DisplayName | Select-Object -Unique
}
try {
    Write-Host 'Office kurulumu' -ForegroundColor Cyan
    Write-Host "Office'i Microsoft'un kendi sunucusundan kurar. Etkinleştirme yapmaz: kendi hesabın ya da ürün anahtarın gerekir.`n"
    if (-not [Environment]::Is64BitOperatingSystem -or [Environment]::OSVersion.Version.Major -lt 10) { throw 'Bu paket 64 bit Windows 10 ve 11 içindir.' }
    # Two Office editions on one PC break each other, so never install over an existing one.
    $var = @(Get-Office)
    if ($var) { throw "Bu bilgisayarda zaten Office var: $($var -join ', '). Önce Ayarlar > Uygulamalar bölümünden kaldır." }
    if ((Get-PSDrive $env:SystemDrive[0]).Free -lt 10GB) { throw 'Diskte en az 10 GB boş yer olmalı.' }

    if (-not $surumler.Contains($Secim)) { throw 'Geçersiz seçim, hiçbir şey yapılmadı.' }
    $s = $surumler[$Secim]
    $kanal = if ($s.kanal) { $s.kanal } else { 'Current' }
    Write-Host "Kurulacak: $($s.ad)" -ForegroundColor Cyan

    New-Item -ItemType Directory $work | Out-Null
    $setup = "$work\setup.exe"
    Write-Host "`nMicrosoft kurulum aracı indiriliyor..."
    & curl.exe -sSL --fail --max-time 120 -o $setup 'https://officecdn.microsoft.com/pr/wsus/setup.exe'
    if ($LASTEXITCODE -ne 0) { throw 'Kurulum aracı indirilemedi. İnternetini kontrol et.' }
    $sig = Get-AuthenticodeSignature $setup
    if ($sig.Status -ne 'Valid' -or $sig.SignerCertificate.Subject -notmatch '^CN=Microsoft Corporation, O=Microsoft Corporation,') { throw "Dosya Microsoft'a ait değil, kullanılmadı." }

    $xml = "$work\ayar.xml"
    [IO.File]::WriteAllText($xml, @"
<Configuration>
  <Add OfficeClientEdition="64" Channel="$kanal">
    <Product ID="$($s.id)"><Language ID="tr-tr" /><ExcludeApp ID="Lync" /><ExcludeApp ID="OneDrive" /></Product>
  </Add>
  <Display Level="Full" />
</Configuration>
"@)
    if ($Deneme) { Get-Content $xml; return }

    Write-Host "$($s.ad) kuruluyor. Windows sorunca Evet'e bas, bilgisayarı kapatma." -ForegroundColor Yellow
    try { $p = Start-Process $setup -ArgumentList "/configure `"$xml`"" -Verb RunAs -Wait -PassThru }
    catch { throw 'Yönetici izni verilmedi, hiçbir şey kurulmadı.' }
    if ($p.ExitCode -ne 0 -or -not (Get-Office)) { throw "Office kurulamadı (kod $($p.ExitCode))." }
    Write-Host "BİTTİ: $($s.ad) kuruldu. Word'ü aç, hesabınla giriş yap ya da ürün anahtarını gir." -ForegroundColor Green
} catch {
    Write-Host "HATA: $($_.Exception.Message)" -ForegroundColor Red
} finally {
    if (Test-Path $work) { Remove-Item $work -Recurse -Force -EA SilentlyContinue }
    if (-not $Deneme) { [void](Read-Host "`nKapatmak için Enter") }
}
