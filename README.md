# Need for Speed: Underground на Orange Pi Zero 3W

Нативная статическая рекомпиляция **Need for Speed: Underground (2003, PC)** для Orange Pi Zero 3W:
игра запускается как обычный бинарник, без Wine, box64 и эмуляторов.

Это не готовый порт «из коробки», а **подробная запись того, как он собран и что пришлось
исправить**: все грабли, с которыми мы столкнулись, описаны в [docs/PITFALLS.md](docs/PITFALLS.md),
пошаговая сборка с командами для копирования — в [INSTALL.md](INSTALL.md).

> **Код порта с нашими правками:** [Haidegger22/nfsu1-recompiled-zero3w](https://github.com/Haidegger22/nfsu1-recompiled-zero3w)
> — форк [mpjsilva/nfsu1-recompiled-r36s](https://github.com/mpjsilva/nfsu1-recompiled-r36s) со всеми
> исправлениями из [docs/PITFALLS.md](docs/PITFALLS.md). Этот репозиторий — документация и сборка,
> исходники с правками — там.

Игровые файлы в репозиторий не входят: нужна своя копия игры.

## Железо и система, на которых проверено

| | |
|---|---|
| Плата | Orange Pi Zero 3W |
| CPU | 8× Cortex-A55 (ядро `6.6.98-sun60iw2`) |
| GPU | PowerVR BXM-4-64, рендер через Vulkan/zink |
| ОС | Debian 13 (Orange Pi 1.0.2 Trixie) |
| Дисплей | 1024×600 |
| Игра | NFSU 1.4.0, `Speed.exe` (см. хеши в INSTALL.md) |

Работает и на обычном Linux aarch64 — скрипт сборки не привязан к плате, всё специфичное для
Zero 3W сведено к двум вещам: `LD_LIBRARY_PATH` (см. грабли №3) и разрешению экрана.

## На чём это построено

Порт целиком стоит на чужой работе, и без неё его бы не было:

| Проект | Автор / репозиторий | Что даёт |
|---|---|---|
| **nfsu1-recompiled-r36s** | [mpjsilva](https://github.com/mpjsilva/nfsu1-recompiled-r36s) | Порт NFSU1 под R36S: скрипт сборки `ports/r36s/build_nfsu1.sh`, слой Direct3D 9 → OpenGL ES 2.0, ввод, звук, слой Windows API. **Наш репозиторий — форк именно этого проекта.** |
| **nfsu2-recompiled** | [codepdbh](https://github.com/codepdbh/nfsu2-recompiled) | Рантайм, на котором работает игра: гостевая память, планировщик, обработка исключений, D3D9-слой. Порт R36S использует его же. |
| **pcrecomp** | [sp00nznet](https://github.com/sp00nznet/pcrecomp) | Статический рекомпилятор x86 → C. Подняты все 22 тысячи функций игры. |
| **UG1VITA** | [NDRWhun](https://github.com/NDRWhun/UG1VITA) | Изучался как альтернатива (рекомпиляция под PS Vita). От идеи отказались: Vita3K на ARM неиграбелен, но проект помог понять устройство игры. |

Отдельное спасибо авторам за то, что код открыт: слой D3D9, рантайм и рекомпилятор — это 99% работы,
мы добавили только то, что нужно для запуска на этой плате.

## Что работает

| | |
|---|---|
| Меню, создание профиля, выбор машины и трассы | 30 FPS (ограничение `--cap30`) |
| Быстрая гонка | 25–30 FPS, HUD, соперники, звук двигателя и шин |
| Нитро + motion blur | работает (был чёрный мир — см. грабли №6) |
| Клавиатура | своя раскладка через порт, сохраняется между запусками (грабли №5) |
| Счётчик FPS | `NFSU2_SHOW_FPS=1` |

## Что мы изменили в форке

Все правки — в форке `nfsu1-recompiled-r36s`, список файлов:

1. `scripts/patch_u1_table_loops.py` — границы таблицы в поднятом коде (иначе SIGSEGV за концом образа).
2. `ports/r36s/main.cpp` — слой ремапа клавиш (`NFSU1_KEYMAP`, `~/.config/nfsu1/keymap.ini`),
   поддержка цифрового блока (`SDLK_KP_*`), подавление Shift в режиме вождения.
3. `ports/r36s/d3d9_gles/` — защита от освобождённых текстур при смене настроек графики
   (`cacheBoundTexture` + реестр живых объектов `d3d9ObjectAlive`), фикс чёрного мира при нитро
   (blend `ZERO/BLENDFACTOR`), диагностика кадра (`/tmp/nfsu_trace`, `[PROBE]`).
4. `android/app/src/main/cpp/guest_kernel.inc` — сохранение гостевого реестра в
   `~/.config/nfsu1/registry.ini` (`NFSU1_REGISTRY`), `guest_files.inc` — регистронезависимый
   поиск файлов, как в Windows.

## Структура репозитория

```text
README.md                        этот файл
INSTALL.md                       пошаговая сборка, все команды копипастой
docs/PITFALLS.md                 все грабли: симптом → причина → лечение
scripts/nfsu1.sh                 лаунчер игры
scripts/patch_u1_table_loops.py  патч границ таблиц (запускать после каждого лифта)
config/keymap.ini                раскладка клавиш (пример рабочей)
```

## Быстрый старт

Коротко: нужен `Speed.exe` версии 1.4.0, чистые данные с CD, форк порта, `pcrecomp` на пине
`35548b8`, каталог функций, лифт, патч таблиц, сборка. Полные команды — [INSTALL.md](INSTALL.md).

```bash
git clone https://github.com/mpjsilva/nfsu1-recompiled-r36s.git
git clone https://github.com/sp00nznet/pcrecomp.git
cd nfsu1-recompiled-r36s && git checkout 35548b8 -- .   # пин — в INSTALL.md
```

## Лицензия и правовой статус

Код порта — под лицензией исходного проекта (см. `LICENSE` форка). Игровые данные, музыка и
логотипы принадлежат EA; в репозитории их нет и быть не может — используйте свою легальную копию.

## Ссылки

* Код порта с правками — https://github.com/Haidegger22/nfsu1-recompiled-zero3w
* Апстрим порта — https://github.com/mpjsilva/nfsu1-recompiled-r36s
* Рантайм — https://github.com/codepdbh/nfsu2-recompiled
* Рекомпилятор — https://github.com/sp00nznet/pcrecomp
