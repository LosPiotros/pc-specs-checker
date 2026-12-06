# PC Specs Checker

A single PowerShell script for Windows 10/11 that lists everything you need to compare your PC against a game's (or program's) system requirements, and saves it to `PC-Specs.txt`.

No install, no admin rights needed, nothing on your PC is changed.

## How to run it

**Option 1: one command, nothing to download.** Open PowerShell and paste:

```powershell
irm https://raw.githubusercontent.com/LosPiotros/pc-specs-checker/main/Get-PCSpecs.ps1 | iex
```

The report is saved to your Desktop as `PC-Specs.txt`.

**Option 2: double-click.** Download this repo (green **Code** button → **Download ZIP**), unzip it, and double-click **`Run-PCSpecs.bat`**. The report is saved next to the script.

**Option 3: run the script yourself.**

```powershell
powershell -ExecutionPolicy Bypass -File "$env:USERPROFILE\Desktop\Get-PCSpecs.ps1"
```

`-ExecutionPolicy Bypass` only applies to that one run; it doesn't change any Windows setting.

To include the TPM check, run it from an admin terminal (right-click Start → **Terminal (Admin)**).

It takes about 20 seconds, because it also asks `dxdiag` for DirectX details.

## What it collects

| Section | What you get | Why it matters for games |
|---|---|---|
| **OS** | Windows edition, 64-bit, version and build | Many games need 64-bit Windows 10/11 |
| **CPU** | Model, cores/threads, base clock, cache | The "Processor" line in requirements |
| | SSE4.2, AVX, AVX2, AVX-512 support | Some newer games won't start without AVX/AVX2 |
| | Virtualization enabled | Needed for Android emulators and Docker |
| **RAM** | Total, DDR type, each stick's size and speed, free RAM right now | The "Memory" line in requirements |
| | Single or dual channel | With built-in graphics, dual-channel can nearly double the frame rate |
| **GPU** | Model, integrated or dedicated, VRAM (real value, not capped at 4 GB) | The most important line in most requirements |
| | Dedicated vs. shared memory | Built-in graphics borrow system RAM |
| | DirectX feature levels, driver model, driver version and date | "Requires DirectX 12" usually means a feature level like 12_1 |
| | Resolution and refresh rate | |
| **Runtimes** | DirectX version, Vulkan, old DirectX 9 runtime, .NET, Visual C++ redistributables | Missing ones cause "missing DLL" errors at launch |
| **Storage** | Each drive, SSD or HDD, NVMe or SATA, free space | Many games now require an SSD and 50–150 GB |
| **Security** | UEFI, Secure Boot, TPM, hypervisor | Anti-cheat in some online games (Valorant, Battlefield 6...) needs Secure Boot and TPM |
| **Power** | Power plan, battery level, plugged in or not | Laptops run much slower on battery or power saving |
| **System** | PC model, motherboard, BIOS version | |
| **Summary** | One line with the key specs | Paste it next to a game's requirements |

## How to compare against a game

Check the game's **Minimum** requirements (Steam store page → scroll to "System Requirements"), in this order:

1. **Graphics card.** The most common reason a game won't run. Compare your GPU to the one listed, for example on [Technical City](https://technical.city/en/video) or by searching "*your GPU* vs *their GPU*". Built-in graphics (Intel UHD/Iris, AMD Radeon Graphics) are well below most listed cards.
2. **RAM.** You need at least the listed amount.
3. **Processor.** Same idea as the graphics card. Also check whether it mentions AVX/AVX2.
4. **Storage.** Make sure you have enough free space, and an SSD if it says "SSD required".
5. **DirectX / OS / anti-cheat.** Usually fine on Windows 11, but check feature level, Secure Boot and TPM for some online games.

Rough rule: meeting **Minimum** means playable on low settings, usually around 30 fps at 1080p or lower. **Recommended** means smooth play on medium–high settings.

**Laptop tips:** play plugged in, use the "Best performance" power mode, close browsers and other apps first, and keep graphics drivers up to date.

## What a script can't tell you

- **CPU boost clock:** look up your CPU model (Windows only reports the base clock).
- **Real performance:** a free benchmark such as 3DMark (Night Raid for built-in graphics, Time Spy for graphics cards) gives a score you can compare with other PCs.
