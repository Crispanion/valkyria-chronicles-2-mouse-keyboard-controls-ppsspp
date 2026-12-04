# Valkyria Chronicles 2 Mouse & Keyboard Controls for PPSSPP

**English** · [Русский — полная инструкция](README.ru.md)

**VC2 Controls** adds configurable mouse and keyboard controls to **Valkyria Chronicles II / Valkyria Chronicles 2** on PC through PPSSPP. Move with WASD, turn the camera with the mouse, aim with variable analog-stick input, and navigate in-game menus. The program switches between camera, aiming and menu modes automatically and provides manual overrides.

**Portable Windows x64 EXE. No AutoHotkey installation required.** The settings interface is in English and uses a dark theme. The documentation is available in English and Russian; the application does not currently have a language switch.

> **Limited testing scope:** gameplay has only been checked on one emulator, **PPSSPP 1.20.4 for Windows x64**, with **Valkyria Chronicles II, Europe, game ID ULES01417, using a Russian translation**. The exact translation patch version and game-image checksum were not recorded. Other emulators, PPSSPP versions, game regions, translations and unmodified English/Japanese releases have **not** been verified. See [Compatibility and testing](#compatibility-and-testing).

## Download

| Download | Contents |
| --- | --- |
| [Download VC2-Controls.exe](https://github.com/Crispanion/valkyria-chronicles-2-mouse-keyboard-controls-ppsspp/releases/latest/download/VC2-Controls.exe) | Ready-to-run Windows x64 application; no installation or AutoHotkey required |
| [Source code ZIP — v1.0.0](https://github.com/Crispanion/valkyria-chronicles-2-mouse-keyboard-controls-ppsspp/releases/download/v1.0.0/VC2-Controls-v1.0.0-source.zip) | Application source, tests and fixtures, packaging scripts, documentation, icon and corresponding runtime source |
| [Releases and checksums](https://github.com/Crispanion/valkyria-chronicles-2-mouse-keyboard-controls-ppsspp/releases) | Release notes, assets and SHA-256 checksums |

The repository keeps the EXE separately and **all application source, tests and build files in one archive**, `VC2-Controls-v1.0.0-source.zip`. You do not need to extract the source archive to use the program. Both language guides remain readable on GitHub.

You can also use **Code → Download ZIP** to download this small set of top-level files, then extract it and run `VC2-Controls.exe`. PPSSPP, the game image, saves and translation patches are **not included**.

## First-time setup

1. Download `VC2-Controls.exe` into a writable folder, for example inside Documents, and run it. If you downloaded the whole repository ZIP instead, extract it first. Do not use a protected system directory. The source archive is optional for running the program.
2. Install or extract PPSSPP separately. Two exact 1.20.4 x64 executables are recognized, as listed below. The [official 1.20.4 Windows x64 download](https://github.com/hrydgard/ppsspp/releases/download/v1.20.4/PPSSPP-v1.20.4-Windows-x64.zip) has a verified binary layout, but has **not** received the same gameplay testing as the original installation.
3. Start PPSSPP once so it creates its configuration files. Locate its Memory Stick through **Settings → System → PSP Memory Stick → Show Memory Stick folder**, or the Windows **File → Open Memory Stick...** command. Open `PSP\SYSTEM` inside that folder, then **close PPSSPP**.
4. Run `VC2-Controls.exe`. Click **Set up PPSSPP** and select `ppsspp.ini` in that `PSP\SYSTEM` folder. An existing `ULES01417_ppsspp.ini` there can also be selected.
5. Read and confirm the setup dialog. The program creates or updates the game-specific profile, saves backups beside changed files, and remembers the selected profile path.
6. Launch PPSSPP and open **Valkyria Chronicles II (ULES01417)**. Leave VC2 Controls running. Controls activate in the focused game window, with the mouse inside its client area.
7. Press **F2 while in the game**, or double-click the VC2 tray icon, to adjust sensitivity and bindings. Click **Apply changes** to save.

Select the Memory Stick for the PPSSPP installation you actually run. It may be inside the emulator's portable directory or under Documents. See the official explanations of [Windows storage locations](https://www.ppsspp.org/docs/getting-started/save-data-and-storage-windows/) and [game-specific configurations](https://www.ppsspp.org/docs/reference/custom-game-configs/).

## Default controls

| Action | Primary | Secondary |
| --- | --- | --- |
| Move forward / backward / left / right | W / S / A / D | — |
| Camera, aiming, in-game menu navigation | Mouse movement | — |
| Enter aim / switch weapon | RMB | E |
| Fire / confirm / camera down | LMB | Z |
| Take cover / cancel / leave aim | Space | X |
| End action | Enter | — |
| Game menu | V | — |
| Camera left / right / up | Q / F / R | — |
| PSP D-pad / fine keyboard adjustments | Arrow keys | — |
| Pause PPSSPP | Esc | — |
| Enable or disable mouse control | P | — |
| Cycle modes manually: camera → aim → menu | C | — |
| Return to automatic mode detection | Shift+C | — |
| Open VC2 settings | F2 | — |

`LMB` = left mouse button; `RMB` = right; `MMB` = middle. Mouse 4 and Mouse 5 are also supported. Actions sharing a PSP button are linked: fire, confirmation and camera down are contextual uses of the same input, not independently assignable actions.

Letter bindings use physical keys, so switching between Latin and Cyrillic layouts does not move WASD. User bindings are translated to a fixed base mapping in PPSSPP. Change preferred keys **inside VC2 Controls**; altering the base emulator mappings can disable the controller until setup is run again.

## Settings window

| Page / control | Behavior |
| --- | --- |
| **Mouse** | Independent camera and aim sensitivity, 5–300%, through sliders or numeric fields |
| **Game bindings → Movement & combat** | Movement, aim, fire, cancel, end action and game menu |
| **Game bindings → Camera & menus** | Camera directions, D-pad actions and emulator pause |
| **Shortcuts** | Mouse toggle, manual mode, automatic mode and settings shortcut |
| **Primary / Secondary** | Two alternative inputs per action; blank removes a binding |
| **Apply changes** | Validate, save and update the running controller |
| **Restore defaults** | Fill the form with defaults; Apply changes is still needed to save |
| **Close** or X | Hide settings; the application keeps running in the system tray |
| **Set up PPSSPP** | Explicit emulator configuration, with PPSSPP closed |

Choose a key or type a combination such as `Ctrl+E`. Invalid inputs and duplicate bindings are rejected with an explanation. Opening settings releases held inputs. Closing without applying discards the edited form when settings are reopened.

Defaults are **camera 100%**, **aim 25%**. Lower values produce less camera movement or analog deflection for the same mouse motion. The game's maximum turn speed, analog quantization and animation rules still apply: this translates PSP controls rather than adding unrestricted native PC mouse-look. Camera sensitivity does not change aim sensitivity or menu navigation.

To exit completely, right-click the tray icon and choose **Exit VC2 Controls**. The tray also provides settings, manual/automatic commands, setup and the guide. The program does not install itself into Windows startup.

## How it works

### Active window and capture state

The main loop looks for the foreground `PPSSPPWindows64.exe` window with `ULES01417` in its title. A native Windows query distinguishes running emulation from PPSSPP's pause UI and native menus. Controls are scoped to that game window.

The requested mouse state is stored separately from PPSSPP's actual capture state. The program reads the verified native flag and sends the configured emulator toggle only when the states differ. It waits for acknowledgement; if confirmation fails, it suspends mouse control instead of repeatedly toggling. PPSSPP itself hides/confines or releases the cursor.

### Automatic camera / aim / menu detection

The visible game viewport is sampled in memory and normalized to **480 × 270**. Fixed pixel patterns and HUD structure identify the Russian action prompts, minimap, action-point bar, soldier-status panel and frame around the shot counter. This is local pattern matching, not an online service or general-purpose OCR.

Reticle shape and size are not used to select the mode. The shot-counter frame and battle HUD provide fallbacks when prompts are absent. A deployment map with dark lines alone is not enough to qualify as a battle screen. Detection was developed from Russian-localized screenshots; another language or HUD may require new patterns.

The state machine requires repeated observations and settling time. After entering aim it can wait through the configured **3.5-second transition interval** before using a HUD-based fallback. A timeout alone does not enable movement: a black or unknown frame keeps motion suspended. Shots, cancel actions and mode changes release pending mouse output before reclassification.

### Three output paths

| Mode | Output |
| --- | --- |
| **Camera** | Windows Raw Input mouse deltas become short directional key pulses; fractional movement accumulates so sensitivity affects small motions |
| **Aim** | Deltas become smoothly decaying, variable left-stick X/Y deflection; two controller-state bytes are written inside the verified emulator process |
| **Menu** | The program holds the F7 gate for PPSSPP mouse-to-D-pad combinations; the emulator handles menu motion |

Camera pulses use a 40 ms quantum with a bounded tail. Aim smoothing uses a 24 ms decay time constant and clears stale motion after 160 ms; reversing direction cancels the previous tail. The input pump uses a nominal 10 ms timer while camera/aim mouse input is active. The session check uses a nominal 75 ms timer; visual polling defaults to 180 ms and is performed by that loop. These are scheduling targets, not a latency or frame-rate guarantee.

Keyboard analog input takes priority over residual mouse aiming. Held outputs are tracked by owner, so releasing one action does not release a key still required by another. Mouse-off, focus loss, settings and normal exit release owned input and reset the stick contribution.

### Pause, focus and manual mode

- **P** turns mouse control off/on. A manual off choice persists after visiting PPSSPP's menu.
- **Esc**, save/load menus and native emulator menus suspend game input. Confirmed return to the game restarts detection; the application does not assume a second Esc is required.
- Focus loss releases output and unregisters the background Raw Input mouse device. Clicks outside the game area, on window decorations or while mouse control is off pass through normally.
- Windows ClickLock is not disabled or reconfigured; ordinary clicks are not simulated/replayed.
- **C** selects camera, aim or menu manually; **Shift+C** requests automatic detection. Manual mode still requires an active game and valid emulator connection. Game transition actions may also request fresh automatic detection.

## Setup changes and stored files

Normal startup, opening settings and Apply changes **do not rewrite PPSSPP configuration**. Only Set up PPSSPP changes emulator files:

| File | Changes |
| --- | --- |
| `PSP\SYSTEM\ULES01417_ppsspp.ini` | Creates/updates the game profile, replaces managed keyboard/mouse inputs, retains gamepad and unrelated mappings; sets `UseMouse=True`, `ConfineMap=True`, `MouseSensitivity=0.1`, `MouseSmoothing=0.5`, `AnalogSensitivity=1.1` |
| `PSP\SYSTEM\ppsspp.ini` | Sets global `AllowMappingCombos=True` and `StrictComboOrder=False`; these also affect other games using global settings |
| `PSP\SYSTEM\controls.ini` | Read as a mapping source if present; never rewritten |
| `VC2-Settings.ini` beside the application | Sensitivity, primary/secondary keys and selected profile path |

Setup writes PPSSPP files as UTF-8. It prepares and validates temporary files, checks PPSSPP stayed closed and the originals were not concurrently edited, saves timestamped `.vc2-backup-...` copies and replaces the targets. Handled write failures trigger an attempt to restore originals. A newly created game profile has no previous profile backup; the global file is still backed up.

Application settings use the Windows INI API and Unicode encoding. Updates keep existing valid preferences. Legacy Russian key names remain readable and display in English. A clean download has no personal INI file; first launch creates defaults.

There are no runtime network requests or uploads. Captured frames stay in memory and are not saved as gameplay screenshots. Unexpected errors may be written to `VC2-errors.log`; review logs before sharing because details may contain local paths.

## Compatibility and testing

**Gameplay checking is limited to one emulator and one game variant:** PPSSPP 1.20.4 Windows x64 with the Russian-translated European ULES01417 release. The author reported that this configuration works; this is not a full-game or all-class certification. The precise translation patch revision and ISO/CSO checksum are unknown.

Two exact executables for the same emulator version are recognized:

| Executable | SHA-256 of `PPSSPPWindows64.exe` | Verification |
| --- | --- | --- |
| Original test installation, PPSSPP 1.20.4 x64 | `27D3EDBB06DC623DAB60877D3E3A975AEF4034C7D4FAC464E92FD4998864D2EC` | Binary checks and user gameplay feedback with localized ULES01417 |
| Official GitHub 1.20.4 Windows x64 archive linked above | `775A0DED7D0C0602F46C3AEED659228D629E98ED77D9E2BD3818C44EB30DE85A` | Offline binary-layout checks only; **no live gameplay verification** in this release |

Full executable hashes, module sizes and code signatures are checked before using known controller/capture addresses. Unknown builds remain disabled even if their displayed version is 1.20.4. The writer changes only two bytes of **emulator controller state**. It does not patch PSP game RAM, emulator code or the mouse-capture flag. No injected threads, drivers or debugger server are used.

Other PPSSPP versions/builds, other emulators, Linux/macOS/Android, Windows ARM64 and 32-bit emulator builds are not supported. Other game IDs/regions, English/Japanese releases, translations, replacement HUDs, arbitrary display stretching and obscuring overlays are unverified. Normal aspect ratio and crop-to-16:9 are accounted for; fixture resizing tests do not establish every renderer/display combination. Gamepad mappings are preserved, but simultaneous gamepad and mouse aiming is unverified.

The **257 passing automated checks** cover classification fixtures and transformed variants, mode transitions, settings, UI handlers, key/button release, focus, analog motion, temporary profile setup and Windows Raw Input registration. Lancer-like missing-prompt cases are synthetic variants, not a recorded lancer battle. The tests do not establish full campaign compatibility, the feel of aiming, physical ClickLock dragging or live save/load behavior on every build. Standalone EXE startup and saving settings from an isolated folder have also been checked.

## Troubleshooting

| Symptom | What to check |
| --- | --- |
| Profile not found / base binding changed | Close PPSSPP and run Set up PPSSPP using the correct Memory Stick folder |
| Unsupported PPSSPP build | Compare the full EXE SHA-256 with the table; a version number alone is insufficient |
| Cannot access the controller | Run both applications at the same permission level; normally neither needs administrator elevation |
| Mouse works on desktop but not in-game | Focus the ULES01417 window, move inside the game area, check P and inspect status through the tray/settings |
| DETECTING MODE does not clear | Wait for a stable, unobscured HUD or select the appropriate mode with C |
| Wrong mode after a screen change | Use C temporarily; Shift+C returns to automatic detection; other localizations are unverified |
| Aim feels too fast | Start with aim 25% and lower it; camera sensitivity is independent |
| Cursor is free in the PPSSPP menu | Expected: normal pointer interaction should be available there |
| PPSSPP did not confirm the toggle | Check profile/build, return to the game and retry P, or restart both applications |
| Settings do not save | Extract the archive and use a writable directory; read the in-window error |
| Window closed but application still running | Close hides settings; Exit VC2 Controls in the tray terminates it |

For bug reports, include app release, Windows version, exact emulator hash, game ID/translation, failing screen/action, and whether C helps. A cropped game screenshot can help reproduce detection problems. Do not attach game images, personal saves or credentials.

## Updating and removal

Exit VC2 Controls before replacing its EXE. Keep `VC2-Settings.ini` to preserve preferences. When moving to another computer or PPSSPP Memory Stick folder, run Set up PPSSPP again.

To remove the application, exit it and remove its extracted folder. To undo emulator setup, close PPSSPP and restore the appropriate timestamped backups of `ppsspp.ini` and the game profile. If setup created a new game profile, remove that profile to return to inherited global configuration. Consider settings edited since the backup before restoring it. Setup does not modify saves or game images.

## Source, build and developer checks

Download and extract **VC2-Controls-v1.0.0-source.zip**, then open PowerShell in its extracted `VC2-Controls-v1.0.0-source` folder. This archive contains all application modules, test fixtures, packaging scripts and matching runtime source. They are intentionally not listed individually in the main repository.

Developers rebuilding the EXE need **AutoHotkey 2.0.21 x64** and **Ahk2Exe**. End users do not. Matching runtime source and notices are included in the archive; see [third-party components](THIRD-PARTY-NOTICES.md).

```powershell
# From the extracted VC2-Controls-v1.0.0-source folder:
.\build.ps1
# Nonstandard build tool locations:
.\build.ps1 -Compiler 'C:\Tools\Ahk2Exe.exe' -Runtime 'C:\Tools\AutoHotkey64.exe'
# Separate complete application source archive:
.\package-source.ps1
# Regression suite:
& 'C:\Program Files\AutoHotkey\v2\AutoHotkey64.exe' /ErrorStdOut .\VC2-Tests.ahk
# Embedded-runtime check without hooks, a game or settings writes:
.\VC2-Controls.exe --check
```

The build script verifies runtime version and runtime-source checksum, compiles all modules with the custom icon, runs the compiled startup check, and creates `dist\VC2-Controls-windows-x64.zip`. The source ZIP includes tests; the smaller portable ZIP includes the runtime modules needed to rebuild the EXE.

Python is optional: fixture tools use Pillow/NumPy; `tests/check_installed_analog.py` needs only the standard library and inspects a PPSSPP EXE/official ZIP without launching it. `VC2-Preview.ahk` is an isolated settings preview: Apply validates without saving or connecting to a game. `VC2-Mouse.ahk` runs the real controller; `--settings` opens settings immediately. The compiled EXE opens settings on startup.

| Source | Responsibility |
| --- | --- |
| `VC2-Mouse.ahk` | Entry point, tray, setup actions and session/output coordination |
| `VC2-UI.ahk` | Dark native settings window |
| `VC2-Config.ahk` | Defaults, binding parser/validation and persistence |
| `VC2-Input.ahk` | Context-sensitive hotkeys, matching releases and shared output ownership |
| `VC2-Aim.ahk` | Raw mouse registration, camera pulses and aim pump |
| `VC2-Analog.ahk` | Smooth analog model and verified emulator adapter |
| `VC2-Emulator.ahk` | Native pause/capture-state reconciliation |
| `VC2-Vision.ahk`, `VC2-Patterns.ahk` | Viewport capture, HUD classification and transition state machine |
| `VC2-Setup.ahk`, `VC2-Profile.ahk` | Explicit setup, profile validation and legacy helpers |
| `VC2-Tests.ahk`, `tests/` | Regression suite, fixtures and verification tools |

Published files exclude personal settings, local paths to the author's game installation, emulator executables, ROM/ISO/CSO files and saves. The test corpus includes small normalized game screenshots for regression tests, not playable game data.

VC2 Controls is an independent fan utility, not an official SEGA or PPSSPP product. Valkyria Chronicles and game artwork belong to their respective owners. Third-party licenses are documented separately; publishing this source does not assign a new license to third-party material.
