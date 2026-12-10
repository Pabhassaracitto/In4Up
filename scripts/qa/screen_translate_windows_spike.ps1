<#
XLAT-SCR-WIN-001 - W0 spike, part S1 (no build needed).

WHAT IT DOES
  Prints the facts the W0 ADR draft still marks "chua do" (not measured):
    1. Windows edition + build number
    2. Monitors: virtual-desktop origin (may be negative), size in PHYSICAL
       pixels, DPI and scale of every monitor, Windows text-scale factor
    3. Which Windows.Graphics.Capture members exist on this build
    4. Which OCR languages Windows.Media.Ocr can use on this machine
       (the key question: is Vietnamese there?)
    5. Optional: runs Windows OCR on ONE image you pass in and prints the
       recognised lines with their bounding boxes and the time taken

WHAT IT DOES NOT DO
  - It does NOT capture the screen. Give it a PNG you saved yourself
    (Win+Shift+S, then save). Use a non-sensitive image: the recognised
    text is written into the report.
  - It does NOT use the network and does NOT install anything.
  - It writes exactly one file: the text report.

HOW TO RUN (Windows PowerShell 5.1 - the blue "Windows PowerShell",
NOT "PowerShell 7": version 7 cannot call the WinRT OCR API directly)

  powershell -NoProfile -ExecutionPolicy Bypass -File scripts\qa\screen_translate_windows_spike.ps1 -Image C:\path\shot.png -Languages "en-US,vi"

  -Image      optional. PNG/JPG to run OCR on.
  -Languages  optional. OCR language tags to try on the image.
  -Out        optional. Report path. Default: .\xlat_scr_win_spike_<build>.txt

STATUS OF THIS SCRIPT
  Written in a Linux sandbox that has no Windows and no PowerShell.
  It has NEVER been executed. Every probe is wrapped in try/catch so one
  failing probe cannot hide the others; a failing probe prints [FAIL] and
  the error text - please paste that back.

  The file is ASCII-only on purpose: Windows PowerShell 5.1 reads a
  BOM-less script as ANSI and would garble Vietnamese text.
#>
param(
    [string]$Image = '',
    [string[]]$Languages = @('en-US', 'vi'),
    [string]$Out = ''
)

$ErrorActionPreference = 'Stop'
$script:Report = New-Object 'System.Collections.Generic.List[string]'
$script:Failures = 0

function Say([string]$text) {
    Write-Host $text
    $script:Report.Add($text)
}

function Probe([string]$name, [scriptblock]$body) {
    try {
        & $body
    }
    catch {
        $script:Failures++
        Say ("  [FAIL] " + $name + " : " + $_.Exception.Message)
    }
}

try { [Console]::OutputEncoding = [System.Text.Encoding]::UTF8 } catch { }

Say '=== XLAT-SCR-WIN-001 W0 spike S1 ==='
Say ('date_utc=' + [DateTime]::UtcNow.ToString('yyyy-MM-dd HH:mm'))

# ---------------------------------------------------------------- 0. shell
Say ''
Say '--- 0. PowerShell'
$edition = 'Desktop'
Probe 'powershell version' {
    if ($PSVersionTable.PSEdition) { $script:edition = [string]$PSVersionTable.PSEdition }
    Say ('  ps_version=' + $PSVersionTable.PSVersion.ToString() + ' edition=' + $script:edition)
}
if ($edition -ne 'Desktop') {
    Say '  [STOP] This is PowerShell 7 (Core). Run the script with Windows PowerShell 5.1:'
    Say '         powershell -NoProfile -ExecutionPolicy Bypass -File <this script>'
    exit 2
}

# ------------------------------------------------------------------- 1. OS
Say ''
Say '--- 1. Windows'
$build = 0
Probe 'registry CurrentVersion' {
    $cv = Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion'
    $script:build = [int]$cv.CurrentBuild
    Say ('  product=' + $cv.ProductName)
    Say ('  display_version=' + $cv.DisplayVersion + ' release_id=' + $cv.ReleaseId)
    Say ('  build=' + $cv.CurrentBuild + '.' + $cv.UBR)
    # ProductName still says "Windows 10" on Windows 11; the build number decides.
    if ($script:build -ge 22000) { Say '  family=Windows 11 (build >= 22000)' }
    else { Say '  family=Windows 10 (build < 22000)' }
}
Probe 'architecture' {
    Say ('  os_64bit=' + [Environment]::Is64BitOperatingSystem + ' process_64bit=' + [Environment]::Is64BitProcess)
}

# ------------------------------------------------------------- 2. monitors
Say ''
Say '--- 2. Monitors (physical pixels, virtual-desktop coordinates)'
$monitorSource = @'
using System;
using System.Collections.Generic;
using System.Runtime.InteropServices;

public static class I4SpikeMonitors
{
    [StructLayout(LayoutKind.Sequential)]
    public struct RECT { public int Left; public int Top; public int Right; public int Bottom; }

    [StructLayout(LayoutKind.Sequential, CharSet = CharSet.Unicode)]
    public struct MONITORINFOEX
    {
        public int cbSize;
        public RECT rcMonitor;
        public RECT rcWork;
        public uint dwFlags;
        [MarshalAs(UnmanagedType.ByValTStr, SizeConst = 32)]
        public string szDevice;
    }

    public delegate bool MonitorEnumProc(IntPtr hMonitor, IntPtr hdc, IntPtr rect, IntPtr data);

    [DllImport("user32.dll")]
    static extern bool EnumDisplayMonitors(IntPtr hdc, IntPtr clip, MonitorEnumProc callback, IntPtr data);

    [DllImport("user32.dll", CharSet = CharSet.Unicode)]
    static extern bool GetMonitorInfo(IntPtr hMonitor, ref MONITORINFOEX info);

    [DllImport("shcore.dll")]
    static extern int GetDpiForMonitor(IntPtr hMonitor, int dpiType, out uint dpiX, out uint dpiY);

    [DllImport("user32.dll")]
    static extern IntPtr SetThreadDpiAwarenessContext(IntPtr context);

    [DllImport("user32.dll")]
    static extern int GetSystemMetrics(int index);

    public static string[] List()
    {
        List<string> rows = new List<string>();

        // DPI_AWARENESS_CONTEXT_PER_MONITOR_AWARE_V2 = -4. Without it Windows hands a
        // DPI-unaware process scaled ("virtualized") coordinates, which is exactly the
        // mistake the app must not make.
        IntPtr previous = IntPtr.Zero;
        try { previous = SetThreadDpiAwarenessContext(new IntPtr(-4)); }
        catch (Exception) { }
        rows.Add("  per_monitor_v2_context=" + (previous != IntPtr.Zero ? "set" : "NOT SET (numbers below may be DPI-virtualized)"));

        // SM_XVIRTUALSCREEN=76, SM_YVIRTUALSCREEN=77, SM_CXVIRTUALSCREEN=78, SM_CYVIRTUALSCREEN=79
        rows.Add("  virtual_desktop left=" + GetSystemMetrics(76) + " top=" + GetSystemMetrics(77)
            + " width=" + GetSystemMetrics(78) + " height=" + GetSystemMetrics(79));

        MonitorEnumProc callback = delegate(IntPtr hMonitor, IntPtr hdc, IntPtr rect, IntPtr data)
        {
            MONITORINFOEX info = new MONITORINFOEX();
            info.cbSize = Marshal.SizeOf(typeof(MONITORINFOEX));
            if (!GetMonitorInfo(hMonitor, ref info))
            {
                rows.Add("  monitor ? : GetMonitorInfo failed");
                return true;
            }
            uint dpiX = 0;
            uint dpiY = 0;
            int hr = -1;
            try { hr = GetDpiForMonitor(hMonitor, 0, out dpiX, out dpiY); }
            catch (Exception) { }
            string dpiText = hr == 0 ? (dpiX + " scale=" + (dpiX * 100 / 96) + "%") : "? (GetDpiForMonitor failed)";
            rows.Add("  monitor " + info.szDevice
                + " primary=" + ((info.dwFlags & 1) != 0)
                + " left=" + info.rcMonitor.Left + " top=" + info.rcMonitor.Top
                + " width=" + (info.rcMonitor.Right - info.rcMonitor.Left)
                + " height=" + (info.rcMonitor.Bottom - info.rcMonitor.Top)
                + " dpi=" + dpiText);
            return true;
        };
        EnumDisplayMonitors(IntPtr.Zero, IntPtr.Zero, callback, IntPtr.Zero);
        GC.KeepAlive(callback);

        if (previous != IntPtr.Zero)
        {
            try { SetThreadDpiAwarenessContext(previous); }
            catch (Exception) { }
        }
        return rows.ToArray();
    }
}
'@
Probe 'monitor enumeration' {
    Add-Type -TypeDefinition $monitorSource -Language CSharp
    foreach ($row in [I4SpikeMonitors]::List()) { Say $row }
    Say '  CHECK BY EYE: width/height must equal the resolution shown in Settings > Display,'
    Say '  and scale must equal the "Scale" percentage there. If not, write the difference down.'
}
Probe 'text scale factor' {
    $factor = 100
    $key = Get-ItemProperty 'HKCU:\Software\Microsoft\Accessibility' -ErrorAction SilentlyContinue
    if ($key -and $key.TextScaleFactor) { $factor = [int]$key.TextScaleFactor }
    Say ('  text_scale_factor=' + $factor + '% (Settings > Accessibility > Text size)')
}

# ---------------------------------------------------- 3. capture API surface
Say ''
Say '--- 3. Windows.Graphics.Capture (API presence only - nothing is captured)'
Probe 'ApiInformation' {
    $api = [Windows.Foundation.Metadata.ApiInformation, Windows.Foundation, ContentType = WindowsRuntime]
    foreach ($v in 6, 7, 8, 10, 12, 14, 15) {
        Say ('  universal_api_contract_v' + $v + '=' + $api::IsApiContractPresent('Windows.Foundation.UniversalApiContract', $v))
    }
    $session = 'Windows.Graphics.Capture.GraphicsCaptureSession'
    Say ('  type GraphicsCaptureSession=' + $api::IsTypePresent($session))
    Say ('  type GraphicsCapturePicker=' + $api::IsTypePresent('Windows.Graphics.Capture.GraphicsCapturePicker'))
    Say ('  type GraphicsCaptureAccess=' + $api::IsTypePresent('Windows.Graphics.Capture.GraphicsCaptureAccess'))
    Say ('  method Direct3D11CaptureFramePool.CreateFreeThreaded=' + $api::IsMethodPresent('Windows.Graphics.Capture.Direct3D11CaptureFramePool', 'CreateFreeThreaded'))
    Say ('  property GraphicsCaptureSession.IsCursorCaptureEnabled=' + $api::IsPropertyPresent($session, 'IsCursorCaptureEnabled'))
    Say ('  property GraphicsCaptureSession.IsBorderRequired=' + $api::IsPropertyPresent($session, 'IsBorderRequired'))
}
Probe 'GraphicsCaptureSession.IsSupported' {
    $sessionType = [Windows.Graphics.Capture.GraphicsCaptureSession, Windows.Graphics, ContentType = WindowsRuntime]
    Say ('  GraphicsCaptureSession.IsSupported()=' + $sessionType::IsSupported())
}
Say ('  note: IGraphicsCaptureItemInterop::CreateForMonitor is a COM interface and cannot be probed')
Say ('        from a script. The ADR draft assumes build >= 18362; this machine is build ' + $build + '.')

# ------------------------------------------------------------------ 4. OCR
Say ''
Say '--- 4. Windows.Media.Ocr languages on this machine'
$ocrType = $null
$languageType = $null
Probe 'load OcrEngine' {
    $engineType = [Windows.Media.Ocr.OcrEngine, Windows.Media, ContentType = WindowsRuntime]
    $script:languageType = [Windows.Globalization.Language, Windows.Globalization, ContentType = WindowsRuntime]
    Say ('  max_image_dimension=' + $engineType::MaxImageDimension)
    $available = @($engineType::AvailableRecognizerLanguages)
    # Published last: later sections run only when the two lines above worked.
    $script:ocrType = $engineType
    Say ('  available_recognizer_languages=' + $available.Count)
    foreach ($language in $available) {
        Say ('    ' + $language.LanguageTag + '  (' + $language.DisplayName + ')')
    }
}

function New-OcrLanguage([string]$tag) {
    try { return $languageType::new($tag) }
    catch { return New-Object -TypeName 'Windows.Globalization.Language' -ArgumentList $tag }
}

$wanted = New-Object 'System.Collections.Generic.List[string]'
foreach ($entry in $Languages) {
    foreach ($tag in ([string]$entry).Split(',')) {
        $clean = $tag.Trim()
        if ($clean -and -not $wanted.Contains($clean)) { $wanted.Add($clean) }
    }
}
if ($ocrType) {
    foreach ($tag in $wanted) {
        Probe ('IsLanguageSupported ' + $tag) {
            $language = New-OcrLanguage $tag
            Say ('  is_language_supported ' + $tag + '=' + $ocrType::IsLanguageSupported($language))
        }
    }
    Probe 'TryCreateFromUserProfileLanguages' {
        $engine = $ocrType::TryCreateFromUserProfileLanguages()
        if ($engine) { Say ('  user_profile_engine=' + $engine.RecognizerLanguage.LanguageTag) }
        else { Say '  user_profile_engine=NONE (no OCR language matches the user profile languages)' }
    }
}

$isAdmin = $false
Probe 'admin check' {
    $principal = New-Object Security.Principal.WindowsPrincipal ([Security.Principal.WindowsIdentity]::GetCurrent())
    $script:isAdmin = $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
}
if ($isAdmin) {
    Probe 'installable OCR capabilities' {
        $caps = @(Get-WindowsCapability -Online -Name 'Language.OCR*')
        Say ('  installable_ocr_capabilities=' + $caps.Count + ' (State: Installed / NotPresent)')
        foreach ($cap in $caps) { Say ('    ' + $cap.Name + '  ' + $cap.State) }
    }
}
else {
    Say '  installable_ocr_capabilities=SKIPPED (needs an elevated PowerShell; optional).'
    Say '    To see the full list, run in an Administrator PowerShell:'
    Say '    Get-WindowsCapability -Online -Name "Language.OCR*" | Format-Table Name,State'
}

# ------------------------------------------------------- 5. OCR on an image
Say ''
Say '--- 5. OCR on the image you passed (-Image)'
if (-not $Image) {
    Say '  SKIPPED: no -Image given.'
}
elseif (-not $ocrType) {
    Say '  SKIPPED: OcrEngine could not be loaded (see section 4).'
}
elseif (-not (Test-Path -LiteralPath $Image)) {
    $script:Failures++
    Say ('  [FAIL] image not found: ' + $Image)
}
else {
    $bitmap = $null
    Probe 'decode image' {
        Add-Type -AssemblyName System.Runtime.WindowsRuntime
        $script:asTaskGeneric = ([System.WindowsRuntimeSystemExtensions].GetMethods() | Where-Object {
                $_.Name -eq 'AsTask' -and $_.GetParameters().Count -eq 1 -and
                $_.GetParameters()[0].ParameterType.Name -eq 'IAsyncOperation`1'
            })[0]

        function script:Await($operation, [Type]$resultType) {
            $task = $script:asTaskGeneric.MakeGenericMethod($resultType).Invoke($null, @($operation))
            $null = $task.Wait(60000)
            if (-not $task.IsCompleted) { throw 'timeout after 60 s' }
            return $task.Result
        }

        $storageFileType = [Windows.Storage.StorageFile, Windows.Storage, ContentType = WindowsRuntime]
        $streamType = [Windows.Storage.Streams.IRandomAccessStream, Windows.Storage, ContentType = WindowsRuntime]
        $accessMode = [Windows.Storage.FileAccessMode, Windows.Storage, ContentType = WindowsRuntime]
        $decoderType = [Windows.Graphics.Imaging.BitmapDecoder, Windows.Graphics, ContentType = WindowsRuntime]
        $bitmapType = [Windows.Graphics.Imaging.SoftwareBitmap, Windows.Graphics, ContentType = WindowsRuntime]
        $script:ocrResultType = [Windows.Media.Ocr.OcrResult, Windows.Media, ContentType = WindowsRuntime]

        $fullPath = (Resolve-Path -LiteralPath $Image).ProviderPath
        $file = Await ($storageFileType::GetFileFromPathAsync($fullPath)) $storageFileType
        $stream = Await ($file.OpenAsync($accessMode::Read)) $streamType
        $decoder = Await ($decoderType::CreateAsync($stream)) $decoderType
        $script:bitmap = Await ($decoder.GetSoftwareBitmapAsync()) $bitmapType
        Say ('  image=' + [System.IO.Path]::GetFileName($fullPath) + ' width=' + $script:bitmap.PixelWidth
            + ' height=' + $script:bitmap.PixelHeight + ' format=' + $script:bitmap.BitmapPixelFormat)
    }

    if ($bitmap) {
        $limit = [int]$ocrType::MaxImageDimension
        if ($bitmap.PixelWidth -gt $limit -or $bitmap.PixelHeight -gt $limit) {
            Say ('  SKIPPED: image is larger than max_image_dimension=' + $limit + ' on one side.')
            Say '           Write this down: the app must tile or downscale such a frame.'
        }
        else {
            foreach ($tag in $wanted) {
                Probe ('OCR ' + $tag) {
                    $language = New-OcrLanguage $tag
                    $engine = $ocrType::TryCreateFromLanguage($language)
                    if (-not $engine) {
                        Say ('  ocr ' + $tag + ' : NO ENGINE (language not installed for OCR)')
                        return
                    }
                    $watch = [System.Diagnostics.Stopwatch]::StartNew()
                    $result = Await ($engine.RecognizeAsync($script:bitmap)) $script:ocrResultType
                    $watch.Stop()
                    $lines = @($result.Lines)
                    Say ('  ocr ' + $tag + ' : engine=' + $engine.RecognizerLanguage.LanguageTag + ' lines=' + $lines.Count
                        + ' elapsed_ms=' + $watch.ElapsedMilliseconds + ' text_angle=' + $result.TextAngle)
                    $shown = 0
                    foreach ($line in $lines) {
                        if ($shown -ge 40) { Say '    ... (only the first 40 lines are printed)'; break }
                        $left = [double]::MaxValue; $top = [double]::MaxValue
                        $right = [double]::MinValue; $bottom = [double]::MinValue
                        $words = @($line.Words)
                        if ($words.Count -eq 0) { continue }
                        foreach ($word in $words) {
                            $r = $word.BoundingRect
                            if ($r.X -lt $left) { $left = $r.X }
                            if ($r.Y -lt $top) { $top = $r.Y }
                            if (($r.X + $r.Width) -gt $right) { $right = $r.X + $r.Width }
                            if (($r.Y + $r.Height) -gt $bottom) { $bottom = $r.Y + $r.Height }
                        }
                        Say ('    [' + [int]$left + ',' + [int]$top + ',' + [int]$right + ',' + [int]$bottom + '] ' + $line.Text)
                        $shown++
                    }
                }
            }
            Say '  CHECK BY EYE: are Vietnamese diacritics correct in the lines above?'
            Say '  Open the image in Paint and compare 2-3 boxes with the pixel position shown there.'
        }
    }
}

# ------------------------------------------------------------- 6. report
Say ''
Say ('=== done. probes_failed=' + $script:Failures + ' ===')
if (-not $Out) { $Out = Join-Path (Get-Location).Path ('xlat_scr_win_spike_' + $build + '.txt') }
try {
    [System.IO.File]::WriteAllLines($Out, $script:Report, (New-Object System.Text.UTF8Encoding $false))
    Write-Host ('Report written to: ' + $Out)
    Write-Host 'Send that file back (or paste it). It contains no image, only the text above.'
}
catch {
    Write-Host ('Could not write the report file: ' + $_.Exception.Message)
    Write-Host 'Copy the console output instead.'
}
if ($script:Failures -gt 0) { exit 1 }
exit 0
