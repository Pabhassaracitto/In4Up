# ---------------------------------------------------------------------------
# PSRC-VIENEU-WIN · ADR-0091 — dựng engine VieNeu-TTS cho Windows x64.
#
# Bối cảnh: bản Windows phát hành KHÔNG có `vieneu_tts.dll` nên Cài đặt ›
# VieNeu báo "Bản cài này chưa kèm engine VieNeu-TTS (libvieneu_tts)…" — câu
# báo đúng sự thật, nhưng là lỗi đóng gói: native wrapper + audio.cpp đều
# chạy được trên Windows, chỉ là CI chưa từng dựng chúng.
#
# Script này dựng 3 DLL rồi chép vào `windows/libs/` (thư mục mà
# windows/CMakeLists.txt đã glob `*.dll` và `install` cạnh in4up.exe):
#   * vieneu_tts.dll — wrapper FFI cho Dart (native/tts_vieneu)
#   * audiocpp.dll   — runtime C API của audio.cpp (ggml link TĨNH bên trong)
#   * sea_g2p_rs.dll — SEA-G2P chữ → phoneme (cargo, `--features capi`)
#
# Model .gguf (~170 MB) + sea_g2p.bin (~60 MB) + giọng KHÔNG đóng gói: tải
# theo nhu cầu trong app (ADR-0091).
#
# Yêu cầu: MSVC x64 trong PATH (Developer PowerShell / ilammy/msvc-dev-cmd),
# CMake ≥ 3.21, Ninja, Rust (rustup, toolchain msvc), git.
#
# Dùng:  pwsh scripts/build_vieneu_windows.ps1 [-OutDir windows/libs]
# ---------------------------------------------------------------------------
param(
    [string]$OutDir = "windows/libs",
    [string]$BuildDir = "build/vieneu-windows"
)

$ErrorActionPreference = "Stop"
$repo = Resolve-Path (Join-Path $PSScriptRoot "..")
Set-Location $repo

function Require-Tool([string]$name) {
    if (-not (Get-Command $name -ErrorAction SilentlyContinue)) {
        throw "[vieneu-win] thiếu công cụ '$name' trong PATH"
    }
}
Require-Tool git
Require-Tool cmake
Require-Tool ninja
Require-Tool cargo
Require-Tool cl

foreach ($sub in @("third_party/audio.cpp", "third_party/sea-g2p")) {
    if (-not (Test-Path "$sub/CMakeLists.txt") -and -not (Test-Path "$sub/Cargo.toml")) {
        git submodule update --init --depth 1 -- $sub
        if ($LASTEXITCODE -ne 0) { throw "[vieneu-win] không init được $sub" }
    }
}
if (-not (Test-Path "third_party/audio.cpp/CMakeLists.txt")) { throw "[vieneu-win] thiếu third_party/audio.cpp" }
if (-not (Test-Path "third_party/sea-g2p/Cargo.toml")) { throw "[vieneu-win] thiếu third_party/sea-g2p" }

# ── 1. audio.cpp + wrapper (cùng CMake project với Android: android/vieneu) ──
cmake -S android/vieneu -B $BuildDir -G Ninja -DCMAKE_BUILD_TYPE=Release
if ($LASTEXITCODE -ne 0) { throw "[vieneu-win] cmake configure thất bại" }
cmake --build $BuildDir --target vieneu_tts --parallel
if ($LASTEXITCODE -ne 0) { throw "[vieneu-win] build vieneu_tts thất bại" }

function Find-Built([string]$name) {
    $hit = Get-ChildItem -Path $BuildDir -Recurse -Filter $name -File -ErrorAction SilentlyContinue |
        Sort-Object LastWriteTime -Descending | Select-Object -First 1
    if (-not $hit) { throw "[vieneu-win] không thấy $name trong $BuildDir" }
    return $hit.FullName
}
$vieneuDll = Find-Built "vieneu_tts.dll"
$audiocppDll = Find-Built "audiocpp.dll"

# ── 2. SEA-G2P C ABI (không PyO3) ─────────────────────────────────────────
Push-Location third_party/sea-g2p
try {
    cargo build --release --locked --no-default-features --features capi
    if ($LASTEXITCODE -ne 0) { throw "[vieneu-win] cargo build sea-g2p thất bại" }
} finally {
    Pop-Location
}
$g2pDll = Join-Path $repo "third_party/sea-g2p/target/release/sea_g2p_rs.dll"
if (-not (Test-Path $g2pDll)) { throw "[vieneu-win] cargo không tạo sea_g2p_rs.dll" }

# ── 3. Chép vào windows/libs (đã được glob + install cạnh in4up.exe) ──────
New-Item -ItemType Directory -Force -Path $OutDir | Out-Null
foreach ($dll in @($vieneuDll, $audiocppDll, $g2pDll)) {
    Copy-Item -Force $dll $OutDir
    $size = [math]::Round((Get-Item $dll).Length / 1MB, 2)
    Write-Host "[vieneu-win] $([IO.Path]::GetFileName($dll)) — $size MB"
}

# ── 4. Kiểm export: thiếu symbol ⇒ app báo "chưa kèm engine" dù có DLL ────
# THƯ-32: mốc breadcrumb — nếu bước này không thấy trong annotation thì
# phần build (cmake/cargo) mới là chỗ chết, không phải verify.
Write-Host "::notice title=VieNeu verify::build xong, bắt đầu verify -Directory $OutDir"
# THƯ-32: kiểm TRƯỚC verify có parse được không — nếu không, pwsh sẽ chết
# im và annotation không nói được dòng nào sai. Parser API chính chủ.
$verifyPath = Join-Path $PSScriptRoot "ci/verify_vieneu_windows_dlls.ps1"
$parseTokens = $null
$parseErrors = $null
[void][System.Management.Automation.Language.Parser]::ParseFile(
    $verifyPath, [ref]$parseTokens, [ref]$parseErrors)
$parseErrorList = @($parseErrors | Where-Object { $null -ne $_ })
foreach ($pe in $parseErrorList) {
    Write-Host ("::error title=verify parse::L{0}:C{1} {2}" -f `
        $pe.Extent.StartLineNumber, $pe.Extent.StartColumnNumber, $pe.Message)
}
if ($parseErrorList.Count -gt 0) {
    throw "[vieneu-win] verify_vieneu_windows_dlls.ps1 lỗi parse (xem annotation)"
}
& $verifyPath -Directory $OutDir
if ($LASTEXITCODE -ne 0) { throw "[vieneu-win] DLL không đạt kiểm tra export" }
Write-Host "[vieneu-win] OK → $OutDir"
