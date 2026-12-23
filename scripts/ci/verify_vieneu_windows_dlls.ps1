# ---------------------------------------------------------------------------
# PSRC-VIENEU-WIN · ADR-0091 — CHẶN phát hành bản Windows thiếu/hỏng engine
# VieNeu-TTS (tương đương scripts/ci/verify_vieneu_native_libs.sh cho APK).
# THƯ-32 (VIENEU-DESKTOP-AUDIT-001): mở rộng beyond "grep tên file" —
# nghiệm thu yêu cầu xác minh thư viện VÀ phụ thuộc được đóng gói, phân
# biệt thiếu file / thiếu phụ thuộc / sai kiến trúc / lỗi khởi tạo.
#
# Fail nếu trong -Directory (thư mục Release cạnh in4up.exe, hoặc windows/libs):
#   1. thiếu vieneu_tts.dll / audiocpp.dll / sea_g2p_rs.dll;
#   2. vieneu_tts.dll không export đủ hàm mà Dart FFI tra
#      (packages/in4up_stt/lib/tts/vieneu_tts_core.dart);
#   3. sea_g2p_rs.dll thiếu một symbol C ABI mà audio.cpp tra (bản PyO3
#      mặc định không có — phải `--no-default-features --features capi`);
#   4. [THƯ-32] sai kiến trúc (không phải x64) — dumpbin /headers;
#   5. [THƯ-32] bảng import thiếu DLL: mọi phụ thuộc PHẢI nằm trong
#      thư mục đóng gói, hoặc là DLL hệ thống Windows đã biết, hoặc là
#      DLL redistributable VC++ (máy đích cần cài VC++ Redist — báo
#      notice, không fail vì đây là yêu cầu hệ thống hợp lệ);
#   6. [THƯ-32] NẠP THỬ THẬT bằng LoadLibraryExW (LOAD_WITH_ALTERED_
#      SEARCH_PATH — tìm phụ thuộc cạnh DLL): lỗi 126 ⇒ thiếu phụ thuộc,
#      193 ⇒ sai kiến trúc, 127 ⇒ thiếu export — fail đúng lớp đó.
#
# Dùng:  pwsh scripts/ci/verify_vieneu_windows_dlls.ps1 -Directory <dir>
# ---------------------------------------------------------------------------
param(
    [Parameter(Mandatory = $true)][string]$Directory
)

$ErrorActionPreference = "Stop"
$fail = $false
# Breadcrumb THƯ-32: mốc đầu tiên trong annotation — nếu không thấy dòng
# này thì script chết trước khi chạy (lỗi parse) và cần xem log từng bước.
Write-Host "::notice title=VieNeu verify::script bắt đầu (Directory=$Directory)"
function Report([string]$message) {
    Write-Host "::error title=VieNeu Windows DLLs::$message"
    $script:fail = $true
}
function Notice([string]$message) {
    Write-Host "::notice title=VieNeu Windows DLLs::$message"
}

$dumpbin = Get-Command dumpbin -ErrorAction SilentlyContinue
if (-not $dumpbin) {
    Write-Host "::error title=VieNeu Windows DLLs::không có dumpbin (cần MSVC trong PATH)"
    exit 1
}

function Get-Exports([string]$path) {
    $out = & dumpbin /nologo /exports $path 2>&1
    $names = @()
    foreach ($line in $out) {
        # "    ordinal hint RVA      name"
        if ($line -match '^\s+\d+\s+[0-9A-Fa-f]+\s+[0-9A-Fa-f]{8}\s+(\S+)') {
            $names += $Matches[1]
        }
    }
    return $names
}

# [THƯ-32] Kiến trúc PE: "8664 machine (x64)" / "14C machine (x86)" / "AA64 machine (ARM64)".
function Get-Machine([string]$path) {
    $out = & dumpbin /nologo /headers $path 2>&1
    foreach ($line in $out) {
        # dòng tóm tắt PE: "            8664 machine (x64)"
        if ($line -match 'machine\s*\(([^)]+)\)') { return $Matches[1] }
    }
    return $null
}

# [THƯ-32] DLL phụ thuộc tĩnh (đúng thứ LoadLibrary giải quyết khi nạp).
function Get-Dependents([string]$path) {
    $out = & dumpbin /nologo /dependents $path 2>&1
    $names = @()
    foreach ($line in $out) {
        if ($line -match 'DLL Name:\s*(\S+)') {
            $names += $Matches[1]
        }
    }
    return $names
}

# DLL hệ thống Windows inbox (không đóng gói, có sẵn mọi máy đích).
$inboxDlls = @(
    'kernel32', 'kernelbase', 'user32', 'gdi32', 'advapi32', 'shell32',
    'ole32', 'oleaut32', 'ws2_32', 'ntdll', 'combase', 'bcrypt', 'crypt32',
    'cryptbase', 'winhttp', 'wininet', 'version', 'psapi', 'imm32',
    'setupapi', 'powrprof', 'shlwapi', 'shcore', 'propsys', 'cfgmgr32',
    'dwmapi', 'uxtheme', 'oleacc', 'secur32', 'ncrypt', 'sspicli',
    'wintrust', 'imagehlp', 'dbghelp', 'avrt', 'mmdevapi', 'hid', 'dxgi',
    'd3d11', 'd3d12', 'opengl32', 'glu32', 'msvcrt', 'ucrtbase', 'comdlg32',
    'comctl32', 'winspool', 'rpcrt4', 'iphlpapi', 'dnsapi', 'wldap32',
    'normaliz', 'mswsock', 'winmm', 'userenv', 'netapi32', 'urlmon',
    'windowscodecs', 'mfplat', 'mfreadwrite', 'wtsapi32', 'powrprof',
    'pdh', 'wevtapi', 'mpr', 'samlib', 'ntdsapi', 'dsrole', 'winbrand'
)
# VC++ Redistributable — KHÔNG inbox, máy đích phải cài VC++ Redist.
# Đóng gói kèm app = đổi cách link CRT (toolchain) — ngoài phạm vi THƯ-32;
# here chỉ BÁO để owner biết lớp lỗi này tồn tại.
$redistDlls = @(
    'vcruntime140', 'vcruntime140_1', 'vcruntime140_2', 'msvcp140',
    'msvcp140_1', 'msvcp140_2', 'msvcp140_atomic', 'msvcp140_codecvt_ids',
    'concrt140', 'vcomp140'
)

function Test-IsInbox([string]$name) {
    $n = ($name -replace '\.dll$', '').ToLowerInvariant()
    if ($n -like 'api-ms-win-*' -or $n -like 'ext-ms-win-*') { return $true }
    return $inboxDlls -contains $n
}
function Test-IsRedist([string]$name) {
    $n = ($name -replace '\.dll$', '').ToLowerInvariant()
    return $redistDlls -contains $n
}

$required = @{
    "vieneu_tts.dll" = @(
        "vieneu_tts_create",
        "vieneu_tts_select_voice",
        "vieneu_tts_synthesize",
        "vieneu_tts_free_audio",
        "vieneu_tts_destroy",
        "vieneu_tts_last_error",
        "vieneu_tts_clone_voice"
    )
    "audiocpp.dll"   = @("audiocpp_model_load", "audiocpp_session_run")
    # Đúng danh sách `impl_->bind(...)` trong
    # third_party/audio.cpp/src/community_models/vieneu_v3_turbo/text_frontend.cpp
    "sea_g2p_rs.dll" = @(
        "sea_g2p_abi_version",
        "sea_g2p_last_error",
        "sea_g2p_open",
        "sea_g2p_close",
        "sea_g2p_string_free",
        "sea_g2p_phonemize",
        "sea_g2p_normalize"
    )
}

try {
    foreach ($dll in $required.Keys) {
        $path = Join-Path $Directory $dll
        if (-not (Test-Path $path)) {
            Report "thiếu $dll trong $Directory"
            continue
        }
        $exports = Get-Exports $path
        foreach ($symbol in $required[$dll]) {
            if ($exports -notcontains $symbol) {
                Report "$dll thiếu export $symbol"
            }
        }

        # [THƯ-32.4] Kiến trúc phải x64 — bản arm64/x86 trúng Windows x64 sẽ
        # lỗi 193 lúc nạp (cùng lớp "sai kiến trúc" với lỗi người dùng báo).
        $machine = Get-Machine $path
        if ($machine -ne $null -and $machine -ne 'x64') {
            Report "$dll sai kiến trúc: machine=$machine (cần x64)"
        }

        # [THƯ-32.5] Bảng import: phụ thuộc phải nằm trong gói / hệ thống /
        # VC++ Redist — thiếu thật ⇒ LoadLibrary lỗi 126 trên máy người dùng
        # dù file DLL vẫn nằm trong ZIP (nguyên nhân 'thiếu engine' thật).
        foreach ($dep in (Get-Dependents $path)) {
            $depPath = Join-Path $Directory $dep
            if (Test-Path $depPath) { continue }
            if (Test-IsInbox $dep) { continue }
            if (Test-IsRedist $dep) {
                Notice "$dll phụ thuộc $dep (VC++ Redistributable — máy đích phải có VC++ Redist)"
                continue
            }
            Report "$dll phụ thuộc ${dep}: KHÔNG có trong $Directory và không phải DLL hệ thống/VC++ đã biết"
        }

        $size = [math]::Round((Get-Item $path).Length / 1MB, 2)
        Write-Host "✓ $dll ($size MB, $($exports.Count) export, machine=$machine)"
    }
} catch {
    # Mọi ngoại lệ (dumpbin, regex, EAP=Stop + native stderr…) thành
    # annotation thay vì chết im — THƯ-32 cần thấy đúng chỗ hỏng.
    Report "lỗi khi kiểm bảng export/kiến trúc/import: $($_.Exception.Message)"
}
Notice "đã qua kiểm export/kiến trúc/import — còn nạp thử LoadLibrary"

# [THƯ-32.6] NẠP THỬ THẬT — không chỉ đọc bảng: LoadLibraryExW với
# LOAD_WITH_ALTERED_SEARCH_PATH (=0x8) tìm phụ thuộc cạnh chính DLL,
# đúng như in4up.exe sẽ nạp. Phân biệt mã lỗi: 126 thiếu phụ thuộc,
# 193 sai kiến trúc, 127 thiếu export/procedure, khác giữ nguyên mã.
# THƯ-32: Add-Type bọc try/catch — lỗi biên dịch C# phải thành annotation,
# không được chết im giữa chừng.
$loadHelperOk = $true
# THƯ-32: dùng chuỗi nhiều dòng thường (KHÔNG here-string @'…'@) — here-string
# là khác biệt parse duy nhất so với bản từng xanh trên CI; chuỗi '…' nhiều
# dòng hợp lệ ở mọi phiên bản pwsh và không có ràng buộc '@ ở đầu dòng.
$loadHelperSource = 'using System;
using System.Runtime.InteropServices;
public static class VieneuDllLoadTest {
    [DllImport("kernel32.dll", SetLastError = true, CharSet = CharSet.Unicode)]
    public static extern IntPtr LoadLibraryExW(string path, IntPtr hFile, uint flags);
    [DllImport("kernel32.dll", SetLastError = true)]
    public static extern bool FreeLibrary(IntPtr hModule);
}'
try {
    Add-Type -TypeDefinition $loadHelperSource
} catch {
    $loadHelperOk = $false
    Report "Add-Type helper LoadLibrary thất bại: $($_.Exception.Message)"
}

if (-not $loadHelperOk) {
    if ($fail) { exit 1 }
    exit 1
}

$LOAD_WITH_ALTERED_SEARCH_PATH = 0x8  # LOAD_WITH_ALTERED_SEARCH_PATH
Notice "đã nạp được helper LoadLibrary — bắt đầu nạp thử từng DLL"
try {
    foreach ($dll in $required.Keys) {
        $path = Join-Path $Directory $dll
        if (-not (Test-Path $path)) { continue }  # đã Report ở trên
        $handle = [VieneuDllLoadTest]::LoadLibraryExW($path, [IntPtr]::Zero, $LOAD_WITH_ALTERED_SEARCH_PATH)
        if ($handle -eq [IntPtr]::Zero) {
            $code = [Runtime.InteropServices.Marshal]::GetLastWin32Error()
            switch ($code) {
                126 { Report "nạp thử $dll THẤT BẠI error 126 — thiếu PHỤ THUỘC (xem bảng import phía trên)" }
                193 { Report "nạp thử $dll THẤT BẠI error 193 — sai KIẾN TRÚC (x86/ARM64?)" }
                127 { Report "nạp thử $dll THẤT BẠI error 127 — thiếu EXPORT/procedure" }
                default { Report "nạp thử $dll THẤT BẠI error $code" }
            }
        } else {
            [void][VieneuDllLoadTest]::FreeLibrary($handle)
            Write-Host "✓ nạp thử $dll — LoadLibrary thành công trên runner"
        }
    }
} catch {
    Report "lỗi khi nạp thử LoadLibrary: $($_.Exception.Message)"
}

if ($fail) { exit 1 }
Write-Host "VieNeu Windows DLLs: đạt"
exit 0
