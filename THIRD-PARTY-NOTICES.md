# Third-party components

VC2-Controls.exe embeds the unmodified **AutoHotkey 2.0.21, 64-bit** runtime. The runtime is licensed under GNU GPL version 2; its bundled libraries have the notices included in `licenses/AutoHotkey.txt` inside the [complete source archive](VC2-Controls-v1.0.0-source.zip). The archive is provided alongside the EXE in this repository and its release downloads.

Inside the complete source archive, the corresponding runtime source is supplied as `third_party/AutoHotkey-v2.0.21-source.zip`, downloaded from the official [AutoHotkey v2.0.21 source archive](https://github.com/AutoHotkey/AutoHotkey/archive/refs/tags/v2.0.21.zip). Its SHA-256 is `5CB484033B027F4D29E99CDB519A2CFE9F3DF6D99EF02DD3D918B6AA1CBE8C6C`.

The complete source archive contains the application modules, build scripts and regression suite. The optional portable ZIP also contains runtime modules in its `source` folder. Ahk2Exe is used to assemble the executable and is available from the [official Ahk2Exe repository](https://github.com/AutoHotkey/Ahk2Exe). It is a build tool, not a dependency that users need to install.

PPSSPP and game files are not included. PPSSPP is a separate project; VC2 Controls is an independent companion application.

## Recognition test images

The application source archive contains small normalized screenshots and derived test frames from Valkyria Chronicles II. They are used to document and test HUD recognition. Game artwork and the Valkyria Chronicles name belong to their respective owners; no ownership of that material is claimed. These fixtures are not a game image or playable game content. No game executable, ROM/ISO/CSO, saves or translation patch is distributed.

## По-русски

Готовый EXE включает неизменённую среду AutoHotkey 2.0.21 x64. В [общем архиве исходников](VC2-Controls-v1.0.0-source.zip) её лицензия и уведомления библиотек находятся в `licenses/AutoHotkey.txt`, соответствующие исходники — в `third_party/AutoHotkey-v2.0.21-source.zip`. Этот архив доступен рядом с EXE в репозитории и в релизе. Ahk2Exe нужен для сборки, но не для запуска готовой программы. Все исходники VC2, тесты и скрипты сборки находятся внутри общего архива.

Тестовые кадры используются для проверки распознавания HUD. Название и графика Valkyria Chronicles принадлежат соответствующим правообладателям. Образы игры, эмулятор, сохранения и русификатор не распространяются. VC2 Controls — независимая утилита.
