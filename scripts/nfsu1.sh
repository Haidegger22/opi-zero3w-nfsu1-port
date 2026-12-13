#!/bin/bash
# Запуск NFSU1 (статическая рекомпиляция) на Orange Pi Zero 3W / Linux aarch64.
#
# Почему именно так:
#   LD_LIBRARY_PATH — иначе грузится вендорский libGLESv2 из /usr/local/lib,
#                     GL-контекст не создаётся (GL_VERSION: null, caps=0).
#   --cap30        — потолок 30 FPS: выше игра на этой плате не держит стабильно.
#   --lang         — русского в данных 1.4 нет, английский ближе всего.
#   NFSU2_SHOW_FPS — счётчик кадров в правом верхнем углу.
#
# Привязки клавиш игра не сохраняет; раскладка задаётся файлом
# ~/.config/nfsu1/keymap.ini (или переменной NFSU1_KEYMAP).
set -e

BUILD="${NFSU1_BUILD:-$HOME/repos/nfsu1-recompiled-r36s/build/nfsu1c}"

if [ ! -x "$BUILD/nfsu1.aarch64" ]; then
    echo "Нет бинарника: $BUILD/nfsu1.aarch64 — соберите игру (см. INSTALL.md)" >&2
    exit 1
fi

cd "$BUILD"
export NFSU2_SHOW_FPS="${NFSU2_SHOW_FPS:-1}"
export LD_LIBRARY_PATH=/usr/lib/aarch64-linux-gnu${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}

exec ./nfsu1.aarch64 --cap30 --lang="English UK" "$@"
