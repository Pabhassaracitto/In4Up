# ---------------------------------------------------------------------------
# PSRC-VIENEU-WIN · ADR-0091 — CHẶN phát hành bản Windows thiếu/hỏng engine
# VieNeu-TTS (tương đương scripts/ci/verify_vieneu_native_libs.sh cho APK).
#
# Fail nếu trong -Directory (thư mục Release cạnh in4up.exe, hoặc windows/libs):
#   1. thiếu vieneu_tts.dll / audiocpp.dll / sea_g2p_rs.dll;
#   2. vieneu_tts.dll không export đủ hàm mà Dart FFI tra
#      (packages/in4up_stt/lib/tts/vieneu_tts_core.dart);
#   3. sea_g2p_rs.dll thiếu một symbol C ABI mà audio.cpp tra (bản PyO3
#      mặc định không có — phải `--no-default-features --features capi`).
#
# Dùng:  pwsh scripts/ci/verify_vieneu_windows_dlls.ps1 -Directory <dir>
# ---------------------------------------------------------------------------
param(
    [Parameter(Mandatory = $true)][string]$Directory
)

$ErrorActionPreference = "Stop"
$fail = $false
function Report([string]$message) {
    Write-Host "::error title=VieNeu Windows DLLs::$message"
    $script:fail = $true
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
    $size = [math]::Round((Get-Item $path).Length / 1MB, 2)
    Write-Host "✓ $dll ($size MB, $($exports.Count) export)"
}

if ($fail) { exit 1 }
Write-Host "VieNeu Windows DLLs: đạt"
exit 0
