# Get-PCSpecs.ps1 - prints the specs that matter for game and program system
# requirements and saves a copy to PC-Specs.txt next to this script (or on the Desktop).
# Takes about 20 seconds because it also asks dxdiag for DirectX details.

$ErrorActionPreference = 'SilentlyContinue'
$out = New-Object System.Collections.Generic.List[string]
function Add($s = '') { $out.Add($s) }
function GB($bytes) { '{0:N1} GB' -f ($bytes / 1GB) }
function YesNo($b) { if ($b) { 'Yes' } else { 'No' } }

Write-Host 'Collecting specs (dxdiag takes a few seconds)...'

# --- dxdiag report, parsed later for DirectX/GPU details ---
$dxFile = Join-Path $env:TEMP 'pcspecs-dxdiag.txt'
Remove-Item $dxFile -ErrorAction SilentlyContinue
Start-Process dxdiag -ArgumentList "/t `"$dxFile`"" -Wait -WindowStyle Hidden
$dx = if (Test-Path $dxFile) { Get-Content $dxFile } else { @() }
function DxValue($label) {
    # every value from the dxdiag report for a label such as "Feature Levels"
    $dx | Where-Object { $_ -match "^\s*$([regex]::Escape($label)):\s*(.+)$" } | ForEach-Object { $Matches[1].Trim() }
}

# CPU instruction sets: some games refuse to start without AVX/AVX2
Add-Type -Namespace Win32 -Name Cpu -MemberDefinition '[DllImport("kernel32.dll")] public static extern bool IsProcessorFeaturePresent(uint f);'

# --- OS ---
$os = Get-CimInstance Win32_OperatingSystem
$cv = Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion'
Add '=== OPERATING SYSTEM ==='
Add "OS:            $($os.Caption) ($($os.OSArchitecture))"
Add "Version/Build: $($cv.DisplayVersion), build $($os.Version).$($cv.UBR)"
Add ''

# --- CPU ---
$cpu = Get-CimInstance Win32_Processor | Select-Object -First 1
Add '=== CPU (Processor) ==='
Add "Model:         $($cpu.Name.Trim())"
Add "Cores/Threads: $($cpu.NumberOfCores) cores / $($cpu.NumberOfLogicalProcessors) threads"
Add "Base clock:    $([math]::Round($cpu.MaxClockSpeed / 1000, 2)) GHz (boost clock is higher; look up the model)"
Add "L2 / L3 cache: $([math]::Round($cpu.L2CacheSize / 1024, 1)) MB / $([math]::Round($cpu.L3CacheSize / 1024, 1)) MB"
Add "SSE4.2:        $(YesNo ([Win32.Cpu]::IsProcessorFeaturePresent(38)))"
Add "AVX:           $(YesNo ([Win32.Cpu]::IsProcessorFeaturePresent(39)))"
Add "AVX2:          $(YesNo ([Win32.Cpu]::IsProcessorFeaturePresent(40)))"
Add "AVX-512:       $(YesNo ([Win32.Cpu]::IsProcessorFeaturePresent(41)))"
# When Windows' own hypervisor (Hyper-V, Memory Integrity, WSL2) is running, the CPU reports
# virtualization as off even though it is on, so treat a running hypervisor as "on".
$cs = Get-CimInstance Win32_ComputerSystem
$virt = $cpu.VirtualizationFirmwareEnabled -or $cs.HypervisorPresent
Add "Virtualization enabled in BIOS: $(YesNo $virt) (needed for emulators like Android/WSA, and Docker)"
Add ''

# --- RAM ---
$sticks = @(Get-CimInstance Win32_PhysicalMemory)
$totalRam = ($sticks | Measure-Object Capacity -Sum).Sum
$ramType = switch ($sticks[0].SMBIOSMemoryType) { 20 {'DDR'} 21 {'DDR2'} 24 {'DDR3'} 26 {'DDR4'} 34 {'DDR5'} 35 {'LPDDR5'} 30 {'LPDDR4'} default {'unknown type'} }
$freeRam = $os.FreePhysicalMemory * 1KB
Add '=== RAM (Memory) ==='
Add "Total:         $(GB $totalRam) $ramType"
Add "Free now:      $(GB $freeRam) (close other programs to free more before gaming)"
foreach ($s in $sticks) {
    $speed = if ($s.ConfiguredClockSpeed) { $s.ConfiguredClockSpeed } else { $s.Speed }
    Add "  Stick:       $(GB $s.Capacity) @ $speed MT/s ($($s.Manufacturer.Trim()), slot $($s.DeviceLocator))"
}
$channel = if ($sticks.Count -ge 2) { 'Probably dual-channel (2+ sticks)' } else { 'Single-channel (1 stick): adding a second stick can speed up built-in graphics a lot' }
Add "Channels:      $channel"
$pf = Get-CimInstance Win32_PageFileUsage | Select-Object -First 1
if ($pf) { Add "Page file:     $('{0:N1}' -f ($pf.AllocatedBaseSize / 1024)) GB (on $($pf.Name))" }
Add ''

# --- GPU ---
Add '=== GPU (Graphics card) ==='
# Win32_VideoController caps VRAM at 4 GB, so read the real value from the registry.
$regGpus = Get-ItemProperty 'HKLM:\SYSTEM\ControlSet001\Control\Class\{4d36e968-e325-11ce-bfc1-08002be10318}\0*' |
    Where-Object { $_.DriverDesc }
$dxNames  = @(DxValue 'Card name')
$dxFeat   = @(DxValue 'Feature Levels')
$dxModel  = @(DxValue 'Driver Model')
$dxDed    = @(DxValue 'Dedicated Memory')
$dxShared = @(DxValue 'Shared Memory')
foreach ($g in Get-CimInstance Win32_VideoController) {
    $vram = $g.AdapterRAM
    $reg = $regGpus | Where-Object { $_.DriverDesc -eq $g.Name } | Select-Object -First 1
    if ($reg.'HardwareInformation.qwMemorySize') { $vram = [uint64]$reg.'HardwareInformation.qwMemorySize' }
    $i = [array]::IndexOf($dxNames, $g.Name)
    $integrated = $g.Name -match 'Intel\(R\) (UHD|Iris|HD|Arc\(TM\) Graphics$)|Radeon\(TM\) Graphics|Radeon Vega'
    Add "Model:         $($g.Name)"
    Add "Type:          $(if ($integrated) { 'Integrated (built into the CPU, shares system RAM)' } else { 'Dedicated graphics card' })"
    Add "VRAM:          $(GB $vram)"
    if ($i -ge 0) {
        Add "  Dedicated:   $($dxDed[$i])"
        Add "  Shared:      $($dxShared[$i]) (borrowed from RAM)"
        Add "DirectX feature levels: $($dxFeat[$i])"
        Add "Driver model:  $($dxModel[$i])"
    }
    Add "Driver:        $($g.DriverVersion) ($($g.DriverDate.ToString('yyyy-MM-dd')))"
    if ($g.CurrentHorizontalResolution) {
        Add "Display:       $($g.CurrentHorizontalResolution)x$($g.CurrentVerticalResolution) @ $($g.CurrentRefreshRate) Hz (max $($g.MaxRefreshRate) Hz)"
    }
    Add ''
}
$hags = (Get-ItemProperty 'HKLM:\SYSTEM\CurrentControlSet\Control\GraphicsDrivers').HwSchMode
Add "Hardware-accelerated GPU scheduling: $(if ($hags -eq 2) {'On'} elseif ($hags -eq 1) {'Off'} else {'Not set / not supported'})"
Add ''

# --- Graphics APIs ---
$sys32 = "$env:WINDIR\System32"
Add '=== GRAPHICS APIs / RUNTIMES ==='
Add "DirectX:       $(@(DxValue 'DirectX Version')[0])"
Add "Vulkan:        $(if (Test-Path "$sys32\vulkan-1.dll") {'Installed'} else {'Not found (some games need it)'})"
Add "DirectX 9 legacy runtime (old games): $(if (Test-Path "$sys32\d3dx9_43.dll") {'Installed'} else {'Not installed (old games may ask for it)'})"
$net = (Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\NET Framework Setup\NDP\v4\Full').Release
$netVer = if ($net -ge 533320) {'4.8.1'} elseif ($net -ge 528040) {'4.8'} elseif ($net -ge 461808) {'4.7.2'} elseif ($net) {'older than 4.7.2'} else {'not found'}
Add ".NET Framework: $netVer"
$uninst = Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*', 'HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\*'
# Names vary by year: "2008 Redistributable - x64", "2010  x86 Redistributable", "v14 Redistributable (x64)"
$vc = $uninst | Where-Object { $_.DisplayName -match 'Visual C\+\+ .*Redistributable' } |
    ForEach-Object {
        if ($_.DisplayName -match 'Visual C\+\+ (v14|\d{4}(-\d{4})?)') {
            $ver = if ($Matches[1] -eq 'v14') { '2015-2022+ (v14)' } else { $Matches[1] }
            $arch = if ($_.DisplayName -match 'x64') { 'x64' } elseif ($_.DisplayName -match 'x86') { 'x86' } else { '' }
            "$ver $arch".Trim()
        }
    } | Sort-Object -Unique
Add "Visual C++ redistributables: $(if ($vc) { $vc -join ', ' } else { 'none found' })"
Add ''

# --- Storage ---
Add '=== STORAGE ==='
foreach ($d in Get-PhysicalDisk) {
    Add "Drive:         $($d.FriendlyName) - $($d.MediaType) via $($d.BusType), $(GB $d.Size)"
}
$freeTotal = 0
foreach ($v in Get-Volume | Where-Object { $_.DriveLetter -and $_.DriveType -eq 'Fixed' }) {
    Add "  $($v.DriveLetter):  $(GB $v.SizeRemaining) free of $(GB $v.Size)"
    $freeTotal += $v.SizeRemaining
}
Add ''

# --- Security features (needed by some anti-cheat systems and Windows 11) ---
Add '=== SECURITY / ANTI-CHEAT REQUIREMENTS ==='
$sb = (Get-ItemProperty 'HKLM:\SYSTEM\CurrentControlSet\Control\SecureBoot\State').UEFISecureBootEnabled
Add "Firmware:      $(if ($env:firmware_type) { $env:firmware_type } else { (Get-ItemProperty 'HKLM:\SYSTEM\CurrentControlSet\Control').PEFirmwareType -replace '^2$','UEFI' -replace '^1$','Legacy BIOS' })"
Add "Secure Boot:   $(if ($sb -eq 1) {'On'} elseif ($sb -eq 0) {'Off (some anti-cheats need it on)'} else {'Unknown'})"
$tpm = Get-CimInstance -Namespace root\cimv2\security\microsofttpm -ClassName Win32_Tpm
if ($tpm) {
    Add "TPM:           Present, version $(($tpm.SpecVersion -split ',')[0]), enabled: $(YesNo $tpm.IsEnabled_InitialValue)"
} else {
    Add 'TPM:           Could not read (run this script as administrator to check)'
}
Add "Hypervisor running: $(YesNo $cs.HypervisorPresent)"
Add ''

# --- Power (laptops slow down a lot on battery / power saving) ---
Add '=== POWER ==='
$plan = (powercfg /getactivescheme) -replace '^.*\((.*)\)\s*$', '$1'
Add "Power plan:    $plan"
$bat = Get-CimInstance Win32_Battery | Select-Object -First 1
if ($bat) {
    $status = switch ($bat.BatteryStatus) { 1 {'On battery'} 2 {'Plugged in'} 3 {'Plugged in, fully charged'} 6 {'Plugged in, charging'} default {"status code $($bat.BatteryStatus)"} }
    Add "Battery:       $($bat.EstimatedChargeRemaining)% - $status (play plugged in for full speed)"
}
Add ''

# --- System ---
$mb = Get-CimInstance Win32_BaseBoard
$bios = Get-CimInstance Win32_BIOS
Add '=== SYSTEM ==='
Add "Computer:      $($cs.Manufacturer) $((Get-CimInstance Win32_ComputerSystemProduct).Version) ($($cs.Model))"
Add "Motherboard:   $($mb.Manufacturer) $($mb.Product)"
Add "BIOS:          $($bios.SMBIOSBIOSVersion) ($($bios.ReleaseDate.ToString('yyyy-MM-dd')))"
Add ''

# --- One-line summary to paste next to a game's requirements ---
$mainGpu = Get-CimInstance Win32_VideoController | Sort-Object AdapterRAM -Descending | Select-Object -First 1
Add '=== SUMMARY (copy this next to a game''s requirements) ==='
Add "OS: $($os.Caption) $($os.OSArchitecture) | CPU: $($cpu.Name.Trim()) | RAM: $(GB $totalRam) $ramType | GPU: $($mainGpu.Name) | DirectX: $(@(DxValue 'DirectX Version')[0]) | Free disk: $(GB $freeTotal)"

Remove-Item $dxFile -ErrorAction SilentlyContinue
$text = $out -join [Environment]::NewLine
Write-Host $text
# Save next to the script, or to the Desktop when run straight from the web (irm | iex)
$saveDir = if ($PSScriptRoot) { $PSScriptRoot } else { [Environment]::GetFolderPath('Desktop') }
$file = Join-Path $saveDir 'PC-Specs.txt'
$text | Set-Content -Path $file -Encoding UTF8
Write-Host "`nSaved to $file"
