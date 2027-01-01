param([switch]$GeriAl,[switch]$Kontrol)
$win='HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Winlogon'
$pl='HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\PasswordLess\Device'
$id=[Security.Principal.WindowsIdentity]::GetCurrent()
$admin=([Security.Principal.WindowsPrincipal]$id).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
$hesap=Get-LocalUser | Where-Object { $_.SID.Value -eq $id.User.Value }
$msHesap="$($hesap.PrincipalSource)" -eq 'MicrosoftAccount'
$eposta=@(Get-ChildItem 'HKCU:\Software\Microsoft\IdentityCRL\UserExtendedProperties' -ErrorAction SilentlyContinue | ForEach-Object PSChildName | Where-Object { $_ -match '^[^\s@]+@[^\s@]+$' })
function Test-Pin { (Get-ItemProperty "HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Authentication\Credential Providers\{D6886603-9D2F-4EB2-B667-1971041FA96B}\$($id.User.Value)" -ErrorAction SilentlyContinue).LogonCredsAvailable -eq 1 }

if($Kontrol){
  "Microsoft hesabı: $msHesap | bulunan e-posta: $($eposta.Count) | PIN var: $(Test-Pin) | otomatik giriş: $((Get-ItemProperty $win).AutoAdminLogon) | yönetici: $admin"
  exit 0
}
if(-not $admin){
  $a="-NoProfile -ExecutionPolicy Bypass -File `"$PSCommandPath`""; if($GeriAl){ $a+=' -GeriAl' }
  try{ Start-Process powershell.exe -ArgumentList $a -Verb RunAs -ErrorAction Stop }catch{ Write-Host 'İzin verilmedi, hiçbir şey değişmedi.' -ForegroundColor Red; Read-Host 'Kapatmak için Enter' }
  exit
}
function Remove-KayitliSifre {
  Add-Type @"
using System; using System.Runtime.InteropServices;
public static class LsaDel {
 [StructLayout(LayoutKind.Sequential)] struct US { public ushort L; public ushort M; public IntPtr B; }
 [StructLayout(LayoutKind.Sequential)] struct OA { public int Len; public IntPtr Root; public IntPtr Name; public uint Attr; public IntPtr SD; public IntPtr QoS; }
 [DllImport("advapi32.dll")] static extern uint LsaOpenPolicy(IntPtr s, ref OA a, uint acc, out IntPtr h);
 [DllImport("advapi32.dll")] static extern uint LsaStorePrivateData(IntPtr h, ref US k, IntPtr d);
 [DllImport("advapi32.dll")] static extern uint LsaClose(IntPtr h);
 public static uint Run() {
  OA a = new OA(); a.Len = Marshal.SizeOf(typeof(OA)); IntPtr h; uint r = LsaOpenPolicy(IntPtr.Zero, ref a, 0x20, out h);
  if (r != 0) return r;
  string n = "DefaultPassword"; US k = new US(); k.B = Marshal.StringToHGlobalUni(n); k.L = (ushort)(n.Length*2); k.M = (ushort)(n.Length*2+2);
  r = LsaStorePrivateData(h, ref k, IntPtr.Zero); LsaClose(h); Marshal.FreeHGlobal(k.B); return r; } }
"@
  [LsaDel]::Run()
}
try{
  $ErrorActionPreference='Stop'
  if($GeriAl){
    Write-Host 'ŞİFRESİZ GİRİŞİ GERİ AL' -ForegroundColor Cyan
    Set-ItemProperty $win AutoAdminLogon '0'
    Set-ItemProperty $win DefaultUserName ''
    Set-ItemProperty $win DefaultDomainName ''
    $s=Remove-KayitliSifre
    # 0 = silindi, 0xC0000034 = zaten kayıtlı şifre yok
    if($s -ne 0 -and $s -ne 3221225524){ Write-Host ('Kayıtlı şifre silinemedi: 0x{0:X}' -f $s) -ForegroundColor Yellow }
    Remove-ItemProperty 'HKCU:\Control Panel\Desktop' DelayLockInterval -ErrorAction SilentlyContinue
    if(Test-Path $pl){ Set-ItemProperty $pl DevicePasswordLessBuildVersion 2 -Type DWord }
    Write-Host 'BİTTİ. Açılışta yine şifre sorulacak.' -ForegroundColor Green
    Write-Host 'PIN istersen: Ayarlar > Hesaplar > Oturum açma seçenekleri > PIN > Ayarla.'
  } else {
    Write-Host 'ŞİFRESİZ GİRİŞ' -ForegroundColor Cyan
    Write-Host 'Dikkat: Bundan sonra bilgisayarı açan herkes dosyalarına ve açık hesaplarına girebilir.' -ForegroundColor Yellow
    if((Read-Host 'Devam etmek için E yaz') -notmatch '^[eE]$'){ Write-Host 'Vazgeçildi, hiçbir şey değişmedi.'; Read-Host 'Kapatmak için Enter'; exit }
    if(Test-Path $pl){ Set-ItemProperty $pl DevicePasswordLessBuildVersion 0 -Type DWord }
    while(Test-Pin){
      Write-Host "`n1) PIN'i KALDIR" -ForegroundColor Cyan
      Write-Host 'Açılan sayfada: PIN (Windows Hello) > Kaldır > Kaldır, sonra Microsoft şifreni yaz.'
      Write-Host 'Kaldır düğmesi basılmıyorsa Ayarlar penceresini kapat, burada Enter''a bas, yeniden açılır.'
      Start-Process 'ms-settings:signinoptions'
      if((Read-Host "PIN'i kaldırınca Enter'a bas (vazgeçmek için V)") -match '^[vV]$'){ throw "Yarıda bırakıldı. Eski haline dönmek için '2 - Geri Al'a çift tıkla." }
    }
    Set-ItemProperty $win AutoAdminLogon '0'
    Write-Host "`n2) ŞİFREYİ KAYDET" -ForegroundColor Cyan
    Write-Host '- Açılan pencerede üstteki kutunun işaretini KALDIR, Uygula de.'
    Write-Host '- Kullanıcı adına dokunma. İki kutuya da hesabının ŞİFRESİNİ yaz, Tamam de.'
    Write-Host '- Microsoft hesabında bu Microsoft şifrendir. PIN ya da Gmail şifresi DEĞİL.' -ForegroundColor Yellow
    Write-Host '- Sonra büyük pencerede de Tamam de.'
    Start-Process "$env:WINDIR\System32\netplwiz.exe" -Wait
    if((Get-ItemProperty $win).AutoAdminLogon -ne '1'){ throw "Şifre kaydedilmedi. '1 - Sifresiz Giris Ac'a yeniden çift tıkla." }
    if($msHesap){
      if($eposta.Count -eq 1){ $ad=$eposta[0] } else { do{ $ad=(Read-Host 'Microsoft hesabının e-postasını yaz').Trim() } until($ad -match '^[^\s@]+@[^\s@]+$') }
      Set-ItemProperty $win DefaultUserName $ad
      Set-ItemProperty $win DefaultDomainName 'MicrosoftAccount'
    }
    Set-ItemProperty 'HKCU:\Control Panel\Desktop' DelayLockInterval -1 -Type DWord
    Write-Host "`nBİTTİ. Şimdi bilgisayarı yeniden başlat." -ForegroundColor Green
    Write-Host 'Yine sorarsa şifren yanlış kaydedilmiştir: şifrenle gir, bu dosyayı yeniden çalıştır.'
  }
}catch{ Write-Host "`n$($_.Exception.Message)" -ForegroundColor Red }
Read-Host "`nKapatmak için Enter"