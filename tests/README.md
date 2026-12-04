# Tests / Проверки

## English

Run the application regression suite from the repository root with AutoHotkey 2.0.21 x64:

```powershell
& 'C:\Program Files\AutoHotkey\v2\AutoHotkey64.exe' /ErrorStdOut .\VC2-Tests.ahk
```

The included `.bgra` files are normalized 480 × 270 frames, four bytes per pixel, in BGRA order. `cases.tsv` lists the classification cases. The suite also includes motion/state logic, input release, native Raw Input registration, UI handlers, settings and temporary profile installation. Temporary INI files are isolated from real PPSSPP configuration. `profile-before-fix.ini` is a minimal legacy control fixture, not a recommended user profile.

To regenerate fixture buffers/variants, install Python with Pillow and NumPy, then run `python tests/prepare_fixtures.py` and `python tests/make_variants.py`. The preparation script defaults to the bundled normalized PNG references; optional `--camera`, `--aim`, `--deployment` paths accept replacement game viewport images. `--deployment-crop LEFT TOP RIGHT BOTTOM` can remove window borders from a replacement deployment image. `build_patterns.py` regenerates application patterns from camera/aim PNG references; doing so changes runtime code and requires rebuilding and rechecking the EXE.

Read-only binary verification, using only the Python standard library:

```powershell
python tests/check_installed_analog.py 'C:\Path\To\PPSSPPWindows64.exe'
# The official PPSSPP download ZIP can also be supplied instead of the EXE.
```

No emulator binary or game image is distributed. Fixture transforms and simulated missing-prompt/lancer cases do not replace real gameplay testing. See the compatibility limits in the root guides and the screenshot notice in THIRD-PARTY-NOTICES.md.

Optional manual diagnostics: `VC2-Click-Probe.ahk` counts presses/releases in its own test window; `tests/VC2-Input-Probe.ahk` demonstrates A-to-B remapping in a dedicated window. These tools are separate from the automated suite and the distributed controller EXE.

## Русский

Основной набор проверок запускается командой выше из корня репозитория через AutoHotkey 2.0.21 x64. `.bgra` — кадры 480 × 270 с четырьмя байтами BGRA на пиксель; `cases.tsv` задаёт ожидаемые режимы. Дополнительно проверяются логика движения и переходов, отпускания ввода, регистрация Raw Input, обработчики интерфейса, сохранение настроек и настройка временных профилей. Реальная конфигурация PPSSPP тестами не меняется. `profile-before-fix.ini` — сокращённый старый профиль только для тестов, не готовая конфигурация для пользователя.

Для пересоздания тестовых кадров нужны Python, Pillow и NumPy: `python tests/prepare_fixtures.py`, затем `python tests/make_variants.py`. По умолчанию используются включённые PNG. Параметры `--camera`, `--aim`, `--deployment` позволяют передать новые изображения игровой области; `--deployment-crop LEFT TOP RIGHT BOTTOM` задаёт обрезку нового кадра расстановки. `build_patterns.py` пересоздаёт рабочие шаблоны приложения, поэтому после него необходимы сборка EXE и повторные проверки.

`check_installed_analog.py` проверяет EXE или официальный ZIP PPSSPP без запуска эмулятора и без записи в процесс. Достаточно стандартной библиотеки Python. Эмулятор и образ игры в тесты не входят. Преобразованные кадры и смоделированный интерфейс без подсказки не заменяют реальный бой; ограничения описаны в основных инструкциях.

Необязательная ручная диагностика: `VC2-Click-Probe.ahk` считает нажатия и отпускания в своём тестовом окне; `tests/VC2-Input-Probe.ahk` демонстрирует переназначение A в B в отдельном окне. Эти инструменты не входят в автоматический запуск проверок или готовый EXE контроллера.
