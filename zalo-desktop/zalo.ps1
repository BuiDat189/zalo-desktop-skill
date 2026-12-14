# zalo.ps1 - dieu khien Zalo PC (Electron) tren MAY NAY qua cay tro nang (agent-desktop).
# Lenh:
#   zalo.ps1 ds [-So 30] [-Cuon N]       danh sach chat: ten | gio | xem truoc (KHONG mo chat). -Cuon N: cuon them N lan de thay chat cu
#   zalo.ps1 chuadoc [-Anh <png>]        tat ca chat CHUA DOC (bo loc "Chua doc" cua Zalo, bam NGAM) + anh chup de doc so tin
#   zalo.ps1 mo -Ten "ten chat"          mo mot chat theo ten (khop mot phan, khong phan biet hoa thuong)
#   zalo.ps1 doc [-So 40] [-Cuon N]      doc N dong chu cuoi cua chat DANG MO; -Cuon N: cuon len N lan de doc tin cu hon
#   zalo.ps1 gui -Toi "ten" -Noi "..." -XacNhan   gui tin vao chat DANG MO (chi khi nguoi dung da OK)
#   zalo.ps1 anh [-Gio 24] [-Den <thu-muc>]       anh nhan/gui gan day (doc tu o dia, khong mo Zalo)
#   zalo.ps1 chup [-Anh <png>]           chup rieng cua so Zalo (chup duoc ca khi bi che)
# Moi lenh tu "danh thuc" tro nang cua Zalo truoc (khong khoi dong lai Zalo).
param(
  [Parameter(Position = 0)][ValidateSet('ds', 'chuadoc', 'mo', 'doc', 'gui', 'anh', 'chup')][string]$Lenh = 'ds',
  [string]$Ten, [string]$Toi, [string]$Noi, [switch]$XacNhan,
  [int]$So = 0, [double]$Gio = 24, [string]$Den, [int]$Cuon = 0,
  [string]$Anh = (Join-Path $env:TEMP 'zalo-chup.png'),
  [switch]$GiuMo   # Zalo dang thu nho ma script mo lai: mac dinh THU NHO LAI khi xong; -GiuMo de giu mo (vd sap mo/gui tiep)
)
$ErrorActionPreference = 'Stop'
[Console]::OutputEncoding = [Text.Encoding]::UTF8
$U = { param($s) [regex]::Unescape($s) }   # chu Viet viet dang \uXXXX de file khong phu thuoc ma hoa
$T_NHAP = & $U '^Nh\u1eadp @, tin nh\u1eafn t\u1edbi (.+)$'
$T_GUI = & $U '^G\u1eedi$'
$T_CHUADOC = & $U 'Ch\u01b0a \u0111\u1ecdc'
$T_TATCA = & $U 'T\u1ea5t c\u1ea3'

function Out-Json($o) { $o | ConvertTo-Json -Depth 6 }
function Fail($m) { Write-Output "LOI: $m"; Restore-State; exit 1 }

# ---------- danh thuc tro nang (MSAA/UIA vao cua so render cua Zalo) ----------
function Wake {
  $p = @(Get-Process Zalo -ErrorAction SilentlyContinue)
  if (-not $p) { Fail 'Zalo PC chua mo tren may nay.' }
  if (-not ('ZaloWake' -as [type])) {
    Add-Type @'
using System; using System.Text; using System.Runtime.InteropServices; using System.Collections.Generic;
public static class ZaloWake {
  delegate bool EnumProc(IntPtr h, IntPtr l);
  [DllImport("user32.dll")] static extern bool EnumWindows(EnumProc cb, IntPtr l);
  [DllImport("user32.dll")] static extern bool EnumChildWindows(IntPtr h, EnumProc cb, IntPtr l);
  [DllImport("user32.dll")] static extern uint GetWindowThreadProcessId(IntPtr h, out uint pid);
  [DllImport("user32.dll", CharSet = CharSet.Unicode)] static extern int GetClassName(IntPtr h, StringBuilder sb, int n);
  [DllImport("user32.dll")] static extern IntPtr SendMessageTimeout(IntPtr h, uint m, IntPtr w, IntPtr l, uint f, uint t, out IntPtr r);
  [DllImport("oleacc.dll")] static extern int AccessibleObjectFromWindow(IntPtr h, uint id, ref Guid iid, [MarshalAs(UnmanagedType.Interface)] out object o);
  public static int Poke(int[] pids) {
    var set = new HashSet<uint>(); foreach (var p in pids) set.Add((uint)p); int n = 0;
    EnumWindows((h, l) => { uint pid; GetWindowThreadProcessId(h, out pid); if (!set.Contains(pid)) return true;
      EnumChildWindows(h, (c, l2) => { var sb = new StringBuilder(128); GetClassName(c, sb, 128);
        if (sb.ToString() == "Chrome_RenderWidgetHostHWND") { IntPtr r;
          SendMessageTimeout(c, 0x3D, IntPtr.Zero, new IntPtr(-4), 2, 2000, out r);
          SendMessageTimeout(c, 0x3D, IntPtr.Zero, new IntPtr(-25), 2, 2000, out r);
          Guid iid = new Guid("618736E0-3C3D-11CF-810C-00AA00389B71"); object o; AccessibleObjectFromWindow(c, 0xFFFFFFFC, ref iid, out o); n++; }
        return true; }, IntPtr.Zero); return true; }, IntPtr.Zero);
    return n; }

  [DllImport("user32.dll")] static extern bool IsIconic(IntPtr h);
  [DllImport("user32.dll")] static extern bool IsWindowVisible(IntPtr h);
  [DllImport("user32.dll")] static extern bool ShowWindow(IntPtr h, int cmd);
  [DllImport("user32.dll")] static extern bool SetWindowPos(IntPtr h, IntPtr after, int x, int y, int cx, int cy, uint f);
  [DllImport("user32.dll", CharSet = CharSet.Unicode)] static extern int GetWindowText(IntPtr h, StringBuilder sb, int n);
  // Cua so chinh cua Zalo (Chrome_WidgetWin_1, tieu de bat dau "Zalo"), ke ca khi dang thu nho
  public static IntPtr FindMain(int[] pids) {
    var set = new HashSet<uint>(); foreach (var p in pids) set.Add((uint)p); IntPtr found = IntPtr.Zero; long best = 0;
    EnumWindows((h, l) => { uint pid; GetWindowThreadProcessId(h, out pid); if (!set.Contains(pid) || !IsWindowVisible(h)) return true;
      var c = new StringBuilder(128); GetClassName(h, c, 128); var t = new StringBuilder(256); GetWindowText(h, t, 256);
      if (c.ToString() == "Chrome_WidgetWin_1" && t.ToString().StartsWith("Zalo")) { RECT r; GetWindowRect(h, out r); long a = (long)(r.R - r.L) * (r.B - r.T); if (IsIconic(h)) a = 1; if (a > best) { best = a; found = h; } }
      return true; }, IntPtr.Zero);
    return found; }
  public static bool Minimized(IntPtr h) { return IsIconic(h); }
  // Mo lai cua so dang thu nho MA KHONG kich hoat, roi day xuong DUOI CUNG (khong che cua so anh dang dung)
  public static void RestoreBehind(IntPtr h) { ShowWindow(h, 4 /*SW_SHOWNOACTIVATE*/); SetWindowPos(h, new IntPtr(1) /*HWND_BOTTOM*/, 0, 0, 0, 0, 0x13 /*NOSIZE|NOMOVE|NOACTIVATE*/); }
  // Thu nho lai ma khong kich hoat
  public static void MinimizeQuiet(IntPtr h) { ShowWindow(h, 7 /*SW_SHOWMINNOACTIVE*/); }

  // Bam NGAM: gui WM_LBUTTON thang vao cua so (khong dung chuot that). Zalo nhan duoc cho cac nut/tab.
  [StructLayout(LayoutKind.Sequential)] public struct POINT { public int X, Y; }
  [StructLayout(LayoutKind.Sequential)] public struct RECT { public int L, T, R, B; }
  [DllImport("user32.dll")] static extern bool ScreenToClient(IntPtr h, ref POINT p);
  [DllImport("user32.dll")] static extern bool PostMessage(IntPtr h, uint m, IntPtr w, IntPtr l);
  [DllImport("user32.dll")] public static extern bool GetWindowRect(IntPtr h, out RECT r);
  [DllImport("user32.dll")] public static extern bool PrintWindow(IntPtr h, IntPtr hdc, uint f);
  [DllImport("user32.dll")] public static extern IntPtr GetForegroundWindow();
  public static void PostClick(IntPtr h, int sx, int sy) {
    var p = new POINT { X = sx, Y = sy }; ScreenToClient(h, ref p); IntPtr l = new IntPtr((p.Y << 16) | (p.X & 0xFFFF));
    PostMessage(h, 0x0200, IntPtr.Zero, l); PostMessage(h, 0x0201, new IntPtr(1), l); PostMessage(h, 0x0202, IntPtr.Zero, l); }
}
'@
  }
  [void][ZaloWake]::Poke([int[]]$p.Id)
}

# Zalo dang thu nho -> mo lai NGAM phia sau (khong cuop chuot/ban phim), danh dau de thu nho lai khi xong
$script:DaMoLai = $false
function Ensure-Open {
  $p = @(Get-Process Zalo -ErrorAction SilentlyContinue)
  if (-not $p) { Fail 'Zalo PC chua mo tren may nay.' }
  Wake
  $h = [ZaloWake]::FindMain([int[]]$p.Id)
  if ($h -eq [IntPtr]::Zero) { return }
  if ([ZaloWake]::Minimized($h)) {
    [ZaloWake]::RestoreBehind($h); $script:DaMoLai = $true; $script:ZaloHwnd = $h
    Start-Sleep -Milliseconds 1500; Wake
  }
}
function Restore-State {
  if ($script:DaMoLai -and -not $GiuMo) { [ZaloWake]::MinimizeQuiet($script:ZaloHwnd) }
}


# ---------- UIA truc tiep (System.Windows.Automation) - KHONG can agent-desktop, KHONG dung chuot/phim ----------
function Get-UiaRoot {
  Add-Type -AssemblyName UIAutomationClient, UIAutomationTypes
  Ensure-Open
  $h = Get-ZaloHwnd; if ($h -eq [IntPtr]::Zero) { Fail 'Khong thay cua so Zalo.' }
  return [System.Windows.Automation.AutomationElement]::FromHandle($h)
}
function Uia-ById($root, $id) { $root.FindFirst('Descendants', (New-Object System.Windows.Automation.PropertyCondition([System.Windows.Automation.AutomationElement]::AutomationIdProperty, $id))) }
$script:W = $null
function Uia-Texts($e) {
  if (-not $script:W) { $script:W = [System.Windows.Automation.TreeWalker]::ControlViewWalker }
  $o = @(); $c = $script:W.GetFirstChild($e)
  while ($c) { $cl = $c.Current.ClassName; $n = "$($c.Current.Name)" -replace "[$([char]0xE000)-$([char]0xF8FF)]", ''
    if ($cl -match 'message-quote') { $o += '[trich: ' + ((Uia-Texts $c) -join ' ') + ']' }
    elseif ($c.Current.ControlType.ProgrammaticName -match 'Text|Hyperlink' -and $n.Trim()) { $o += $n.Trim() } else { $o += Uia-Texts $c }
    $c = $script:W.GetNextSibling($c) }
  return $o
}
# Doc tin chat dang mo: moi tin mot dong "nguoi gui noi dung gio"; dong "== ..." la moc ngay/gio
function Uia-Messages($root) {
  $in = Uia-ById $root 'messageViewScroll'; if (-not $in) { Fail 'Khong thay khung tin nhan (chua mo chat nao?).' }
  $W = [System.Windows.Automation.TreeWalker]::ControlViewWalker; $o = @(); $c = $W.GetFirstChild($in)
  while ($c) { $cl = $c.Current.ClassName
    if ($c.Current.ControlType.ProgrammaticName -match 'Text') { if ("$($c.Current.Name)".Trim()) { $o += "== $($c.Current.Name)" } }
    elseif ($cl -notmatch 'avatar') { $t = ((Uia-Texts $c) -join ' ') -replace '\s+', ' ' -replace '( (/-[a-z]+|:>|:o|:-\(\(|:-h))+', ''; if ($t.Trim()) { $o += $t.Trim() } }
    $c = $W.GetNextSibling($c) }
  return $o
}
# Cuon LEN ngam: ScrollIntoView tren phan tu dau tien -> Zalo tu tai them tin cu (khong chuot, khong dua Zalo len)
function Uia-LoadOlder($root) {
  $in = Uia-ById $root 'messageViewScroll'; $f = [System.Windows.Automation.TreeWalker]::ControlViewWalker.GetFirstChild($in)
  if ($f) { $f.GetCurrentPattern([System.Windows.Automation.ScrollItemPattern]::Pattern).ScrollIntoView() }
  Start-Sleep -Milliseconds 2500
}
function Uia-Title($root) { $h = Uia-ById $root 'header'; if ($h) { return ((Uia-Texts $h) | Where-Object { $_ -notmatch '^\d+$' } | Select-Object -First 1) } }


# Danh sach chat dang tai (UIA): ten | gio | xem truoc, lay tu cac dong chu cua moi conv-item, gom theo toa do Y
function Uia-ChatRows($root) {
  $list = Uia-ById $root 'conversationList'; if (-not $list) { return @() }
  $out = @()
  foreach ($it in @($list.FindAll('Descendants', [System.Windows.Automation.Condition]::TrueCondition) | Where-Object { $_.Current.ClassName -match '\bconv-item\b' })) {
    $cells = foreach ($q in @($it.FindAll('Descendants', (New-Object System.Windows.Automation.PropertyCondition([System.Windows.Automation.AutomationElement]::ControlTypeProperty, [System.Windows.Automation.ControlType]::Text))))) {
      try { $b = $q.Current.BoundingRectangle; if (-not $b.IsEmpty -and -not [double]::IsInfinity($b.Y)) { [pscustomobject]@{ y = [int]$b.Y; x = $b.X; n = ("$($q.Current.Name)" -replace "[$([char]0xE000)-$([char]0xF8FF)]", '') } } } catch { } }
    $lines = @($cells | Group-Object y | Sort-Object { [int]$_.Name } | ForEach-Object { ((($_.Group | Sort-Object x | ForEach-Object { $_.n }) -join '') -replace '[\s\u00A0]+', ' ').Trim() } | Where-Object { $_ -and $_ -notmatch '^\d+$' })
    if (-not $lines) { continue }
    # dong dau: "ten" va "gio" co the cung hang (gio nam ben phai) -> tach theo o chu xa nhat ben phai
    $first = @($cells | Group-Object y | Sort-Object { [int]$_.Name } | Where-Object { ((($_.Group | ForEach-Object { $_.n }) -join '').Trim()) -notmatch '^\d*$' } | Select-Object -First 1).Group | Sort-Object x
    $ten = $lines[0]; $gio = ''
    if ($first.Count -gt 1) { $gap = 0; $cut = -1; for ($i = 1; $i -lt $first.Count; $i++) { $g = $first[$i].x - $first[$i - 1].x; if ($g -gt $gap) { $gap = $g; $cut = $i } }
      if ($gap -gt 60) { $ten = ((($first[0..($cut - 1)] | ForEach-Object { $_.n }) -join '') -replace '[\s\u00A0]+', ' ').Trim(); $gio = ((($first[$cut..($first.Count - 1)] | ForEach-Object { $_.n }) -join '') -replace '[\s\u00A0]+', ' ').Trim() } }
    $out += [pscustomobject]@{ ten = $ten; gio = $gio; xem_truoc = (($lines | Select-Object -Skip 1) -join ' '); el = $it }
  }
  return $out
}
# Bam ngam vao o chu dung bang $text (vd tab "Chua doc"/"Tat ca") - UIA tim toa do, PostClick
function Click-TextUia($root, $text) {
  $n = $root.FindFirst('Descendants', (New-Object System.Windows.Automation.PropertyCondition([System.Windows.Automation.AutomationElement]::NameProperty, $text)))
  if (-not $n) { Fail "Khong thay '$text' tren Zalo." }
  $r = $n.Current.BoundingRectangle; [ZaloWake]::PostClick((Get-ZaloHwnd), [int]($r.X + $r.Width / 2), [int]($r.Y + $r.Height / 2)); Start-Sleep -Milliseconds 1200
}

# ---------- doc cay: tra ve goc document cua Zalo (do sau toi da 50) ----------
function Get-Tree([switch]$Bounds) {
  $bf = @(); if ($Bounds) { $bf = @('--include-bounds') }
  Ensure-Open
  for ($i = 0; $i -lt 3; $i++) {
    $o = agent-desktop snapshot --app Zalo.exe --compact | ConvertFrom-Json
    if (-not $o.ok) { Fail "snapshot: $($o.error.code) $($o.error.message)" }
    $script:doc = $null
    function F($n) { if ($n.role -eq 'document' -and $n.ref_id -and -not $script:doc) { $script:doc = $n.ref_id }; foreach ($c in $n.children) { F $c } }
    F $o.data.tree
    if ($script:doc) {
      $x = agent-desktop snapshot --root $script:doc --max-depth 50 @bf | ConvertFrom-Json
      if ($x.ok -and $x.data.ref_count -gt 150) { return $x.data.tree }
    }
    Wake; Start-Sleep -Milliseconds 1500
  }
  Fail 'Khong doc duoc noi dung Zalo (tro nang chua bat). Thu mo cua so Zalo (khong thu nho) roi chay lai.'
}
function Texts($q) {
  $a = @()
  if ($q.role -eq 'statictext') {
    $s = ("$($q.name)" -replace "[$([char]0xE000)-$([char]0xF8FF)]", '' -replace '\s+', ' ').Trim()   # bo ky tu icon (vung rieng)
    if ($s) { $a += $s }
  }
  foreach ($c in $q.children) { $a += Texts $c }; return $a
}
function Find-First($q, [scriptblock]$pred) { if (& $pred $q) { return $q }; foreach ($c in $q.children) { $r = Find-First $c $pred; if ($r) { return $r } }; return $null }
function Find-All($q, [scriptblock]$pred) { $a = @(); if (& $pred $q) { $a += $q }; foreach ($c in $q.children) { $a += Find-All $c $pred }; return $a }

function Get-Chats($tree) {
  $t = Find-First $tree { param($n) $n.role -eq 'table' }
  if (-not $t) { return @() }
  $items = @(); foreach ($wrap in $t.children) { foreach ($it in $wrap.children) { $items += $it } }
  $out = @()
  foreach ($it in $items) {
    $node = $it; while (@($node.children).Count -eq 1) { $node = $node.children[0] }   # boc cac lop chi co 1 con
    $parts = @($node.children)
    if ($parts.Count -lt 3) { continue }
    $badge = (Texts $parts[0]) -join ' '
    $name = (Texts $parts[2]) -join ' '
    if (-not $name) { continue }
    $time = (Texts $parts[3]) -join ' '
    $rest = @(); for ($k = 4; $k -lt $parts.Count; $k++) { $rest += Texts $parts[$k] }
    # luu y: so in tren anh dai dien NHOM la so thanh vien, KHONG phai so tin chua doc (huy hieu chua doc khong co chu trong cay)
    $out += [pscustomobject]@{ ten = $name; gio = $time; xem_truoc = ($rest -join ' '); ref = $it.ref_id }
  }
  return $out
}

function Set-Clip($v) { if (Get-Process LogonUI -ErrorAction SilentlyContinue) { Fail 'May dang KHOA man hinh - khong dung duoc clipboard/phim. Doi nguoi dung mo khoa.' }; for ($i = 0; $i -lt 8; $i++) { try { Set-Clipboard -Value $v; return } catch { Start-Sleep -Milliseconds 250 } }; Fail 'Clipboard dang bi ung dung khac giu, thu lai sau.' }
function Get-Clip { for ($i = 0; $i -lt 5; $i++) { try { return (Get-Clipboard -Raw) } catch { Start-Sleep -Milliseconds 200 } }; return $null }
function Get-ZaloHwnd { Wake; return [ZaloWake]::FindMain([int[]](Get-Process Zalo).Id) }

# Bam ngam vao o chu co ten dung bang $text (vd tab "Chua doc"/"Tat ca")
function Click-TextQuiet($text) {
  $t = Get-Tree -Bounds
  $n = Find-First $t { param($q) $q.role -eq 'statictext' -and ("$($q.name)" -replace '\s+', ' ').Trim() -eq $text -and $q.bounds }
  if (-not $n) { Fail "Khong thay '$text' tren Zalo." }
  [ZaloWake]::PostClick((Get-ZaloHwnd), [int]($n.bounds.x + $n.bounds.width / 2), [int]($n.bounds.y + $n.bounds.height / 2))
  Start-Sleep -Milliseconds 1200
}

# Chup rieng cua so Zalo bang PrintWindow (khong can dua len truoc)
function Save-Shot($path) {
  Add-Type -AssemblyName System.Drawing
  $h = Get-ZaloHwnd; $r = New-Object ZaloWake+RECT; [void][ZaloWake]::GetWindowRect($h, [ref]$r)
  $bmp = New-Object System.Drawing.Bitmap ($r.R - $r.L), ($r.B - $r.T)
  $g = [System.Drawing.Graphics]::FromImage($bmp); $hdc = $g.GetHdc()
  [void][ZaloWake]::PrintWindow($h, $hdc, 2); $g.ReleaseHdc($hdc); $bmp.Save($path); $g.Dispose(); $bmp.Dispose()
  return $path
}

# Cuon bang CON LAN CHUOT THAT (Zalo khong nhan cuon ngam): dua Zalo len truoc, lan tai ($x,$y), roi tra lai cua so anh dang dung
$script:CuaSoTruoc = $null
function Begin-Borrow {
  if (Get-Process LogonUI -ErrorAction SilentlyContinue) { Fail 'May dang KHOA man hinh - Windows chan chuot/phim/clipboard. Doi nguoi dung mo khoa roi chay lai (doc ngam ds/doc/chuadoc van thu duoc).' }
  $w = (agent-desktop list-windows | ConvertFrom-Json).data | Where-Object { $_.is_focused -and $_.app_name -ne 'Zalo.exe' } | Select-Object -First 1
  if ($w) { $script:CuaSoTruoc = $w.id }
  $null = agent-desktop --headed focus-window --app Zalo.exe
}
function End-Borrow { if ($script:CuaSoTruoc) { $null = agent-desktop --headed focus-window --window-id $script:CuaSoTruoc } }
function Wheel-At($x, $y, $dy) { $r = agent-desktop --headed mouse-wheel --x ([int]$x) --y ([int]$y) "--dy=$dy" | ConvertFrom-Json; Start-Sleep -Milliseconds 800; return $r.ok }

# Ghep doan cu (A, o tren) voi doan moi (B, o duoi) theo phan chong lan dai nhat
function Merge-Lines($A, $B) {
  $A = @($A); $B = @($B)
  if ($A.Count -eq 0) { return $B }; if ($B.Count -eq 0) { return $A }
  # 1) moc: 3 dong dau cua B (doan moi hon) nam o dau trong A (doan cu, vua cuon len) -> lay A truoc moc + B
  $m = [Math]::Min(3, $B.Count)
  for ($j = 0; $j -le $A.Count - $m; $j++) {
    $ok = $true; for ($i = 0; $i -lt $m; $i++) { if ($A[$j + $i] -ne $B[$i]) { $ok = $false; break } }
    if ($ok) { if ($j -eq 0) { return $B } else { return @($A[0..($j - 1)] + $B) } }
  }
  # 2) moc nguoc: 3 dong cuoi cua A nam trong B -> A + phan sau moc cua B
  $m = [Math]::Min(3, $A.Count); $tail = $A[($A.Count - $m)..($A.Count - 1)]
  for ($j = 0; $j -le $B.Count - $m; $j++) {
    $ok = $true; for ($i = 0; $i -lt $m; $i++) { if ($B[$j + $i] -ne $tail[$i]) { $ok = $false; break } }
    if ($ok) { $s = $j + $m; if ($s -ge $B.Count) { return $A } else { return @($A + $B[$s..($B.Count - 1)]) } }
  }
  # 3) chong lan hau to/tien to
  for ($k = [Math]::Min($A.Count, $B.Count); $k -gt 0; $k--) {
    $ok = $true; for ($i = 0; $i -lt $k; $i++) { if ($A[$A.Count - $k + $i] -ne $B[$i]) { $ok = $false; break } }
    if ($ok) { if ($k -eq $B.Count) { return $A } else { return @($A + $B[$k..($B.Count - 1)]) } }
  }
  return @($A + $B)
}

function Get-Header($tree) {
  # thanh tieu de chat dang mo: group co ten "  <Ten chat>  <phu de>" nam truoc nut "Tim kiem tin nhan"/"Thong tin hoi thoai"
  $g = Find-First $tree { param($n) $n.role -eq 'group' -and $n.ref_id -and "$($n.name)" -match '^\s{1,3}\S' -and (@($n.available_actions) -contains 'SetFocus' -or @($n.children).Count -ge 2) }
  if ($g) { return ("$($g.name)" -replace '\s+', ' ').Trim() } else { return $null }
}

function Get-Composer($tree) {
  # o soan = to tien gan nhat co SetValue cua dong goi y "Nhap @, tin nhan toi <ten>"
  $script:hit = $null
  function Walk($q, $chain) {
    if ($q.role -eq 'statictext' -and "$($q.name)" -match $T_NHAP) { $script:hit = @{ to = $Matches[1].Trim(); chain = $chain } ; return }
    foreach ($c in $q.children) { if (-not $script:hit) { Walk $c (@($chain) + @($q)) } }
  }
  Walk $tree @()
  if (-not $script:hit) { return $null }
  $ed = $null; foreach ($a in ($script:hit.chain | Select-Object -Last 8)) { if ($a.available_actions -contains 'SetValue') { $ed = $a } }
  return @{ to = $script:hit.to; ref = $ed.ref_id }
}

switch ($Lenh) {
  'ds' {
    # UIA ngam; -Cuon N: cuon danh sach bang ScrollIntoView dong cuoi (khong chuot)
    $root = Get-UiaRoot
    $all = [ordered]@{}; foreach ($c in (Uia-ChatRows $root)) { if (-not $all.Contains($c.ten)) { $all[$c.ten] = $c } }
    for ($i = 0; $i -lt $Cuon; $i++) {
      $rows = @(Uia-ChatRows $root); if (-not $rows) { break }
      $rows[-1].el.GetCurrentPattern([System.Windows.Automation.ScrollItemPattern]::Pattern).ScrollIntoView(); Start-Sleep -Milliseconds 1200
      foreach ($c in (Uia-ChatRows $root)) { if (-not $all.Contains($c.ten)) { $all[$c.ten] = $c } }
    }
    $c = @($all.Values); if ($So -gt 0) { $c = $c | Select-Object -First $So }
    $c | Select-Object ten, gio, xem_truoc | Format-Table -AutoSize -Wrap | Out-String -Width 220
    "($($c.Count) chat; chi doc danh sach, KHONG mo chat nao. So tin chua doc KHONG co trong cay tro nang -> dung lenh chuadoc)"
  }
  'chuadoc' {
    $root = Get-UiaRoot
    Click-TextUia $root $T_CHUADOC          # bam NGAM tab "Chua doc"
    try {
      $c = @(Uia-ChatRows $root)
      $shot = Save-Shot $Anh
      "Co $($c.Count) chat CHUA DOC (bo loc 'Chua doc' cua Zalo):"
      $c | Select-Object ten, gio, xem_truoc | Format-Table -AutoSize -Wrap | Out-String -Width 220
      "Anh chup cua so (doc huy hieu so tin, cham do, bieu tuong tat thong bao): $shot"
    } finally { Click-TextUia $root $T_TATCA }   # tra ve tab "Tat ca"
  }
  'chup' {
    Ensure-Open
    "Da chup: $(Save-Shot $Anh)"
  }
  'mo' {
    if (-not $Ten) { Fail 'Thieu -Ten' }
    # NGAM hoan toan (14/12): KHONG go chu (SetValue/WM_CHAR deu keo Zalo len hoac khong an).
    # Tim dong chat KHOP DUNG TEN trong danh sach; khong thay thi cuon ngam danh sach (ScrollIntoView dong cuoi) toi -Cuon lan (mac dinh 40).
    $root = Get-UiaRoot
    if (Uia-ById $root 'searchResultList') { Fail 'O tim kiem cua Zalo dang co chu (dang o che do tim) - nho anh xoa o tim kiem truoc. Khong go ngam duoc.' }
    $list = Uia-ById $root 'conversationList'; if (-not $list) { Fail 'Khong thay danh sach chat.' }
    $want = ($Ten -replace '[\s\u00A0]+', ' ').Trim().ToLower().Normalize()
    $hit = $null; $max = if ($Cuon -gt 0) { $Cuon } else { 40 }
    for ($k = 0; $k -le $max -and -not $hit; $k++) {
      $items = @($list.FindAll('Descendants', [System.Windows.Automation.Condition]::TrueCondition) | Where-Object { $_.Current.ClassName -match '\bconv-item\b' })
      foreach ($it in $items) {
        $nm = $null; $t = [System.Windows.Automation.TreeWalker]::ControlViewWalker
        # ten chat = cac o chu lien nhau co toa do Y giong o chu dai nhat dong dau
        $txt = @($it.FindAll('Descendants', (New-Object System.Windows.Automation.PropertyCondition([System.Windows.Automation.AutomationElement]::ControlTypeProperty, [System.Windows.Automation.ControlType]::Text))))
        $cells = foreach ($q in $txt) { try { $b = $q.Current.BoundingRectangle; if (-not [double]::IsInfinity($b.Y) -and -not $b.IsEmpty) { [pscustomobject]@{ y = [int]$b.Y; x = $b.X; n = $q.Current.Name } } } catch { } }
        foreach ($g in ($cells | Group-Object y)) { $line = ((($g.Group | Sort-Object x | ForEach-Object { $_.n }) -join '') -replace '\s+', ' ').Trim().ToLower().Normalize(); if ($line -eq $want) { $nm = $line } }
        if ($nm) { $hit = $it; break }
      }
      if (-not $hit -and $items) { $items[-1].GetCurrentPattern([System.Windows.Automation.ScrollItemPattern]::Pattern).ScrollIntoView(); Start-Sleep -Milliseconds 1200 }
    }
    if (-not $hit) { Fail "Khong thay chat ten dung '$Ten' sau $max lan cuon ngam danh sach. Kiem lai ten (phai DUNG NGUYEN TEN nhu Zalo hien)." }
    $hit.GetCurrentPattern([System.Windows.Automation.ScrollItemPattern]::Pattern).ScrollIntoView(); Start-Sleep -Milliseconds 600
    $r = $hit.Current.BoundingRectangle
    $wr = New-Object ZaloWake+RECT; [void][ZaloWake]::GetWindowRect((Get-ZaloHwnd), [ref]$wr)
    if ($r.Y -lt $wr.T -or ($r.Y + $r.Height) -gt $wr.B) { Fail 'Dong chat nam ngoai cua so, khong bam ngam duoc.' }
    [ZaloWake]::PostClick((Get-ZaloHwnd), [int]($r.X + $r.Width / 2), [int]($r.Y + $r.Height / 2)); Start-Sleep -Milliseconds 1500
    $t = Uia-Title $root
    if (("$t" -replace '[\s\u00A0]+', ' ').Trim().ToLower().Normalize() -ne $want) { "CANH BAO: chat dang mo la '$t', khong khop '$Ten'."; exit 2 }
    "Da mo (ngam): $t"
    break
  }
  'doc' {
    # UIA truc tiep: thay ca tin da tai nhung nam ngoai man hinh; -Cuon dung ScrollIntoView (ngam)
    $root = Get-UiaRoot
    for ($i = 0; $i -lt $Cuon; $i++) { Uia-LoadOlder $root }
    $m = @(Uia-Messages $root)
    $n = if ($So -gt 0) { $So } elseif ($Cuon -gt 0) { 100000 } else { 60 }
    "=== Chat dang mo: $(Uia-Title $root) - $([Math]::Min($n, $m.Count)) dong cuoi$(if ($Cuon) { " (da tai them $Cuon lan)" }) ==="
    $m | Select-Object -Last $n
  }
  'gui' {
    if (-not $XacNhan) { Fail 'Gui tin can -XacNhan, va CHI dung sau khi nguoi dung da OK dung noi dung + nguoi nhan.' }
    if (-not $Toi -or -not $Noi) { Fail 'Thieu -Toi hoac -Noi' }
    Wake; $tree = Get-Tree
    $cp = Get-Composer $tree
    if (-not $cp) { Fail 'Khong thay o soan trong (o soan dang co chu do?). Khong gui.' }
    if ($cp.to -ne $Toi) { Fail "Chat dang mo la '$($cp.to)', KHONG phai '$Toi'. Khong gui." }
    if (-not $cp.ref) { Fail 'Khong xac dinh duoc o soan.' }
    $old = $null; $old = Get-Clip
    try {
      Set-Clip $Noi
      # Zalo khong nhan chu ghi ngam (SetValue) -> phai dua Zalo len truoc ~2 giay, dan bang phim that
      $null = agent-desktop --headed focus-window --app Zalo.exe
      $null = agent-desktop --headed click $cp.ref
      $null = agent-desktop --headed press ctrl+a --app Zalo.exe
      $null = agent-desktop --headed press backspace --app Zalo.exe
      $p = agent-desktop --headed press ctrl+v --app Zalo.exe | ConvertFrom-Json
      if (-not $p.ok) { Fail "Dan chu loi: $($p.error.code) $($p.error.message)" }
      Start-Sleep -Milliseconds 700
      $tree2 = Get-Tree
      # KIEM LAN 2 ngay truoc khi bam Gui: tieu de khung chat dang mo phai la $Toi (phong khi chat bi chuyen giua chung)
      $head = Get-Header $tree2
      if (-not $head -or -not $head.StartsWith($Toi)) {
        $null = agent-desktop --headed press ctrl+a --app Zalo.exe; $null = agent-desktop --headed press backspace --app Zalo.exe
        Fail "Chat dang mo da doi (tieu de: '$head'). Da xoa nhap, KHONG gui."
      }
      $btn = Find-First $tree2 { param($n) $n.ref_id -and "$($n.name)" -match $T_GUI }
      if (-not $btn) { Fail 'Khong thay nut Gui sau khi dan (Zalo chua nhan chu). Chua gui gi.' }
      $r = agent-desktop click $btn.ref_id | ConvertFrom-Json
      if (-not $r.ok) { Fail "Bam Gui loi: $($r.error.code) $($r.error.message)" }
      Start-Sleep -Milliseconds 1500
      $first = ($Noi -split "`n")[0].Trim()
      $ok = @(Texts (Get-Tree)) -contains $first -or (@(Texts (Get-Tree)) | Where-Object { $_ -like "*$first*" })
      if ($ok) { "DA GUI toi '$Toi': $Noi" } else { "Da bam Gui nhung CHUA thay tin trong khung chat - kiem tra lai bang lenh doc." }
    } finally { if ($null -ne $old) { try { Set-Clip $old } catch { } } }
  }
  'anh' {
    $cfg = Get-Content (Join-Path $env:APPDATA 'ZaloData\config.json') -Raw | ConvertFrom-Json
    $root = Split-Path $cfg.db_path.location -Parent   # vd D:\Zalo Data
    $media = Join-Path $root 'media'
    if (-not (Test-Path $media)) { Fail "Khong thay thu muc anh $media" }
    $since = (Get-Date).AddHours(-$Gio)
    $f = Get-ChildItem $media -Recurse -File -Include *.jpg, *.jpeg, *.png, *.webp, *.gif, *.jxl -ErrorAction SilentlyContinue |
      Where-Object { $_.LastWriteTime -ge $since -and $_.FullName -match '\\picture\\' } | Sort-Object LastWriteTime -Descending
    "Anh trong $Gio gio qua: $($f.Count) tep (thu muc 'picture'; .jxl can doi dinh dang moi xem duoc)"
    $f | Select-Object -First 40 | ForEach-Object {
      $conv = Split-Path (Split-Path $_.DirectoryName -Parent) -Leaf
      "{0}  hoi thoai={1}  {2:N0} KB  {3}" -f $_.LastWriteTime.ToString('dd/MM HH:mm'), $conv, ($_.Length / 1KB), $_.FullName
    }
    if ($Den) { New-Item -ItemType Directory -Force $Den | Out-Null; $f | Select-Object -First 40 | Copy-Item -Destination $Den; "Da chep toi $Den" }
  }
}

Restore-State   # tra Zalo ve thu nho neu script da tu mo lai
