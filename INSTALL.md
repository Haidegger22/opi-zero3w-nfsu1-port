# Сборка порта шаг за шагом

Всё ниже проверено на Orange Pi Zero 3W (Debian 13, aarch64). Команды можно копировать блоками.

Сборка занимает **около 1,5–2 часов** (22 тысячи функций поднимаются в C, затем компилируются 77 объектов).
Держите плату с охлаждением: при сборке все 8 ядер загружены на 100%.

## 0. Что нужно заранее

**Железо/система:**

```bash
sudo apt update
sudo apt install -y build-essential git python3 p7zip-full crossbuild-essential-arm64 libsdl2-dev
```

**Игра — своя легальная копия.** Нужны:

* `SPEED.EXE` **строго версии 1.4.0**:

| | |
|---|---|
| Размер | 3 178 496 байт |
| MD5 | `22c731fe0c0c41fe14ce80b728b6cbe0` |
| SHA-256 | `35654f401383be9af0dbff0d11a92220a17579a01030005de6943e63e03f460f` |

Проверить свою копию:

```bash
md5sum SPEED.EXE
```

Если хеш другой — игра не запустится: адреса функций в других сборках иные, поднятый код будет мусором
(см. [PITFALLS.md](docs/PITFALLS.md), грабли №1).

* Данные с **оригинальных CD** (CD1 + CD2): папки `Global`, `Cars`, `Tracks`, `FrontEnd`, `Sound`,
  `SNDSTREAMS`, `SpeechStreams`, `Languages`, `Movies`, `fx`.

## 1. Разложить игру

```bash
mkdir -p ~/games/nfsu1-iso
cd ~/games/nfsu1-iso
7z x ~/Downloads/NFSU_CD1.iso
7z x ~/Downloads/NFSU_CD2.iso
cp /путь/к/вашей/копии/SPEED.EXE ~/games/nfsu1-iso/Speed.exe
ls ~/games/nfsu1-iso        # Global Cars Tracks FrontEnd Sound ... Speed.exe
```

Данные из репаков не годятся: там изменённые текстуры и модели, порт на них падает.

## 2. Забрать исходники

```bash
mkdir -p ~/repos && cd ~/repos

# порт: наш форк (апстрим + все исправления из docs/PITFALLS.md)
git clone https://github.com/Haidegger22/nfsu1-recompiled-zero3w.git nfsu1-recompiled-r36s
# если нужен чистый апстрим без правок — вместо строки выше:
# git clone https://github.com/mpjsilva/nfsu1-recompiled-r36s.git
cd nfsu1-recompiled-r36s

# рекомпилятор и его патчи (18 штук, лежат в репозитории порта)
git clone https://github.com/sp00nznet/pcrecomp.git ../pcrecomp
cd ../pcrecomp && git checkout 35548b8 && cd ../nfsu1-recompiled-r36s
for p in patches/pcrecomp/*.patch; do git -C ../pcrecomp am "$(realpath "$p")"; done
```

Проверка, что рекомпилятор собран как надо:

```bash
git -C ../pcrecomp log --oneline -1     # должен быть 35548b8 или ваш коммит поверх него
ls patches/pcrecomp/*.patch | wc -l     # 18
```

## 3. Каталог функций

```bash
cd ~/repos/nfsu1-recompiled-r36s
PCRECOMP=$HOME/repos/pcrecomp python3 nfsu1/scripts/run_lift.py catalog \
  ~/games/nfsu1-iso/Speed.exe nfsu1/seeds.json /tmp/nfsu1-catalog.json
```

Ожидаемый результат в конце: **`22284 functions`** за ~9 минут. Если число сильно другое — почти
наверняка взят не тот `Speed.exe`, вернитесь к шагу 0.

## 4. Лифт (x86 → C)

```bash
mkdir -p src/recomp/gen3
PCRECOMP=$HOME/repos/pcrecomp python3 nfsu1/scripts/run_lift.py lift \
  ~/games/nfsu1-iso/Speed.exe /tmp/nfsu1-catalog.json src/recomp/gen3 --split 400
```

Ожидаемо: `60 файлов`, ~289 МБ, около 3 минут, в конце `"icall_sites": 13884`.

## 5. Патч границ таблиц (обязательно после каждого лифта)

`src/recomp/gen3` генерируется заново, поэтому патч запускается **каждый раз после лифта**:

```bash
python3 scripts/patch_u1_table_loops.py src/recomp/gen3
```

Скрипт ищет циклы вида `MEM32(eax * 4 + 0x71B7B0)` (сканирование таблицы свободных слотов) и
вставляет границу `0x1E2EE`: без неё цикл уходит за конец образа и игра падает в `sub_00410A00`
на адресе `0x795000` (образ кончается на `0x794368`).

Полный текст скрипта — в [`scripts/patch_u1_table_loops.py`](scripts/patch_u1_table_loops.py).

## 6. Сборка

```bash
cd ~/repos/nfsu1-recompiled-r36s
GEN=$PWD/src/recomp/gen3 OUT=$PWD/build/nfsu1c CROSS= JOBS=4 \
GUEST_CFLAGS="-O2 -mcpu=cortex-a55 -fno-pie -DNFS_FIXED_GUEST_BASE=0x1000000000ULL -DRECOMP_TLS=__thread \
-DRECOMP_TLS_STRUCT -ftls-model=local-exec -fno-math-errno -fno-stack-clash-protection \
-fno-stack-protector -DNFS_X87_LOCAL" \
nice -n 5 bash ports/r36s/build_nfsu1.sh
```

Результат: `build/nfsu1c/nfsu1.aarch64` (~63 МБ) и 77 собранных объектов.

Строка `ERROR: imports too-new symbol versions: @GLIBC_2.35/2.36/2.38` в конце — это проверка из
скрипта R36S, бинарник при этом собирается и работает на Debian 13. Игнорируйте, если бинарник появился.

## 7. Данные игры рядом с бинарником

```bash
ln -s ~/games/nfsu1-iso ~/repos/nfsu1-recompiled-r36s/build/nfsu1c/gamedata
```

Если рантайм откажется работать с симлинком — скопируйте данные реальными файлами (1,4 ГБ).

## 8. Лаунчер

Положите [`scripts/nfsu1.sh`](scripts/nfsu1.sh) в `~/nfsu1.sh`, поправьте пути и запускайте:

```bash
chmod +x ~/nfsu1.sh
~/nfsu1.sh
```

Ключевые строки лаунчера и зачем они:

```bash
export NFSU2_SHOW_FPS=1                              # счётчик кадров в углу
export LD_LIBRARY_PATH=/usr/lib/aarch64-linux-gnu    # Mesa вместо вендорского libGLESv2
exec ./nfsu1.aarch64 --cap30 --lang="English UK"
```

* `--cap30` — потолок 30 FPS (выше игра на этой плате не держит стабильно).
* `--lang="English UK"` — русского в данных 1.4 нет; английский ближе всего.

## 9. Раскладка клавиш

Игра **не сохраняет** привязки управления между запусками (пишет их только в память). Поэтому
раскладка задаётся на уровне порта — файлом `~/.config/nfsu1/keymap.ini`:

```ini
# физическая клавиша = скан-код, который игра ждёт по умолчанию (hex)
1c=c8      # Enter -> Up   (газ)
39=d0      # Space -> Down (тормоз)
26=2a      # L     -> Shift (ручник; по умолчанию E-brake = Shift!)
c8=39      # Up    -> Space (нитро; по умолчанию Nitrous = Space!)
0f=d2      # Tab   -> Insert (передача вверх)
2c=d3      # Z     -> Delete (передача вниз)
10=30      # Q     -> B (обзор назад)
02=2e      # 1     -> C (камера)
49=2e      # NumPad 9 -> C (камера)
52=13      # NumPad 0 -> R (сброс машины)
```

Файл можно указать и переменной `NFSU1_KEYMAP=/путь/к/keymap.ini`. Подробности и подводные камни —
[PITFALLS.md](docs/PITFALLS.md), грабли №5.

## 10. Проверка

```bash
~/nfsu1.sh > /tmp/nfsu1.log 2>&1 &
sleep 20 && grep -E "FPS|GL_VERSION" /tmp/nfsu1.log | tail -5
```

Ожидаемо: окно игры, заставка 1.4.0, в углу `30.0 FPS`, в логе нет `GL_VERSION: null`.

## Если что-то пошло не так

Симптом → причина → лечение собраны в [docs/PITFALLS.md](docs/PITFALLS.md): чёрный мир при нитро,
падение на `0x795000`, `GL_VERSION: null`, ETXTBSY при пересборке, сброс привязок, цифровой блок и т.д.
