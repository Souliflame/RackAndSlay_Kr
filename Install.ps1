param([Parameter(Mandatory=$true)][string]$GameDir)
$ErrorActionPreference = 'Stop'
$dataDir = Join-Path (Resolve-Path -LiteralPath $GameDir).Path 'Rack and Slay_Data'
$files = @(
    @{ Path = 'resources.assets'; Original = '9C8B5E66051529D0C0FC3D176C3097DF66146214A124672480C6D07D782DC736'; Korean = 'FE6E25731B6BF509F323FC04A4103CF214E2DB0BF01AFE40B83F36EBE8BCEECB' }
    @{ Path = 'Managed/Assembly-CSharp.dll'; Original = '177CEDA50E6BC0773EF808A783E53ED5F67BA54CEA6702D2D502C4191625A67B'; Korean = '621F320A65F2BED68672EEA47A5916622E1CCADCD64CF8430D84CACAD8A2BBEB' }
)
if (!(Test-Path -LiteralPath $dataDir -PathType Container)) { throw 'Select the Rack and Slay installation directory.' }
if (Get-Process -Name 'Rack and Slay' -ErrorAction SilentlyContinue) { throw 'Please close Rack and Slay first.' }
if (-not ('RackAndSlayDelta' -as [type])) {
    Add-Type -TypeDefinition @'
using System.Runtime.InteropServices;
public static class RackAndSlayDelta {
    [DllImport("msdelta.dll", CharSet = CharSet.Unicode, ExactSpelling = true, SetLastError = true)]
    public static extern bool ApplyDeltaW(long flags, string source, string delta, string target);
}
'@
}
$pending = @()
foreach ($file in $files) {
    $file.Target = Join-Path $dataDir $file.Path
    $hash = (Get-FileHash -LiteralPath $file.Target -Algorithm SHA256).Hash
    if ($hash -eq $file.Korean) { continue }
    if ($hash -ne $file.Original) { throw "Unsupported build or modified file: $($file.Path). Expected Steam build 20300272." }
    $pending += $file
}
if (!$pending.Count) { Write-Output 'The Korean patch is already installed.'; return }
$work = [IO.Directory]::CreateDirectory((Join-Path $dataDir ('ko-' + [guid]::NewGuid()))).FullName
$installed = @()
try {
    foreach ($file in $pending) {
        $name = [IO.Path]::GetFileName($file.Target)
        $delta = Join-Path $PSScriptRoot "patch/$name.delta"
        $file.New = Join-Path $work $name
        $file.Backup = Join-Path $work "$name.original"
        if (![RackAndSlayDelta]::ApplyDeltaW(0, $file.Target, $delta, $file.New)) { throw "Cannot apply delta for $name." }
        if ((Get-FileHash -LiteralPath $file.New).Hash -ne $file.Korean) { throw "Output verification failed for $name." }
    }
    foreach ($file in $pending) {
        [IO.File]::Replace($file.New, $file.Target, $file.Backup)
        $installed += $file
    }
} catch {
    foreach ($file in $installed) { [IO.File]::Replace($file.Backup, $file.Target, $file.New) }
    throw
}
foreach ($file in $installed) { [IO.File]::Delete($file.Backup) }
[IO.Directory]::Delete($work)
Write-Output 'Installed. Select Korean in the language menu at the bottom left of the main menu.'
