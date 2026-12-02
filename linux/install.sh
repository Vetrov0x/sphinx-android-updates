#!/bin/sh
# Сфинкс для Linux — установка одной строкой (без root, всё в ~/.local):
#   curl -fsSL https://vetrov0x.github.io/sphinx-android-updates/linux/install.sh | sh
# Имя для заявки можно передать заранее:  curl -fsSL https://vetrov0x.github.io/sphinx-android-updates/linux/install.sh | SPHINX_NAME="Имя" sh
# Не включать сразу:                      ... | SPHINX_NO_START=1 sh
# Весь код внутри функции, вызов в последней строке: оборванная загрузка ничего не запустит.

sphinx_install() {
  set -u
  VERSION=1.0.0
  BASE=${SPHINX_BASE:-https://vetrov0x.github.io/sphinx-android-updates/linux}
  SUM_aarch64=70387896fa560b156c8fb4816bc3b9d4e80cd8a5a08bbb1fb937e82fcdda5772
  SUM_x86_64=dada4e36f5a12733b7715e20789274be23f4a3fc6025ccd03c1cbc6850ccd452

  say() { printf '%s\n' "$*"; }
  die() { printf 'Сфинкс: %s\n' "$*" >&2; return 1; }

  [ "$(uname -s)" = Linux ] || { die "этот установщик только для Linux"; return 1; }
  case "$(uname -m)" in
    aarch64|arm64|armv8l) A=aarch64; SUM=$SUM_aarch64 ;;
    x86_64|amd64) A=x86_64; SUM=$SUM_x86_64 ;;
    *) die "процессор $(uname -m) пока не поддерживается"; return 1 ;;
  esac
  [ -n "${HOME:-}" ] && [ -d "$HOME" ] || { die "не задана домашняя папка"; return 1; }

  LIB="$HOME/.local/lib"; BIN="$HOME/.local/bin"; CFG="${XDG_CONFIG_HOME:-$HOME/.config}/sphinx"
  NAME="sphinx-linux-$VERSION-$A"
  mkdir -p "$LIB" "$BIN" "$CFG" || { die "не создать папки в $HOME/.local"; return 1; }
  chmod 700 "$CFG"
  TGZ="$LIB/.$NAME.$$.tar.gz"
  drop() { [ -e "$TGZ" ] && rm "$TGZ"; return 0; }

  say "Сфинкс $VERSION для Linux ($A): скачиваю…"
  if command -v curl >/dev/null 2>&1; then
    curl -fL --retry 3 --connect-timeout 20 --progress-bar -o "$TGZ" "$BASE/$NAME.tar.gz" || { drop; die "не скачалось: $BASE/$NAME.tar.gz"; return 1; }
  elif command -v wget >/dev/null 2>&1; then
    wget -q -O "$TGZ" "$BASE/$NAME.tar.gz" || { drop; die "не скачалось: $BASE/$NAME.tar.gz"; return 1; }
  else
    die "нужен curl или wget (Arch: pacman -S curl)"; return 1
  fi

  if command -v sha256sum >/dev/null 2>&1; then GOT=$(sha256sum "$TGZ" | cut -d' ' -f1)
  elif command -v shasum >/dev/null 2>&1; then GOT=$(shasum -a 256 "$TGZ" | cut -d' ' -f1)
  elif command -v openssl >/dev/null 2>&1; then GOT=$(openssl dgst -sha256 "$TGZ" | sed 's/.*= *//')
  else drop; die "нечем проверить сумму (нужен sha256sum)"; return 1
  fi
  if [ "$GOT" != "$SUM" ]; then
    drop; die "сумма файла не совпала — не ставлю (ожидалось $SUM, получено $GOT)"; return 1
  fi
  say "Сумма совпала."

  WAS_ON=""
  if [ -x "$BIN/sphinx" ] && [ -f "$CFG/enabled" ]; then
    WAS_ON=1
    "$BIN/sphinx" off >/dev/null 2>&1
  fi
  tar -xzf "$TGZ" -C "$LIB" || { drop; die "не распаковалось"; return 1; }
  drop
  ln -sfn "$NAME" "$LIB/sphinx" && ln -sfn "$LIB/sphinx/sphinx" "$BIN/sphinx" || { die "не создать ссылки в $BIN"; return 1; }
  "$BIN/sphinx" version >/dev/null 2>&1 || { die "программа не запускается на этой системе"; return 1; }

  cat > "$CFG/shell.sh" <<'SH'
# Сфинкс: команда sphinx и прокси в новых окнах (файл пишет установщик)
case ":$PATH:" in *":$HOME/.local/bin:"*) ;; *) PATH="$HOME/.local/bin:$PATH"; export PATH ;; esac
sphinx() {
  command sphinx "$@"; __sphinx_rc=$?
  case "${1:-}" in on|off) eval "$(command sphinx env 2>/dev/null)" ;; esac
  return $__sphinx_rc
}
[ -n "${SPHINX_NO_AUTO:-}" ] || eval "$(command sphinx env 2>/dev/null)"
SH
  LINE='[ -f "${XDG_CONFIG_HOME:-$HOME/.config}/sphinx/shell.sh" ] && . "${XDG_CONFIG_HOME:-$HOME/.config}/sphinx/shell.sh"  # sphinx'
  for rc in "$HOME/.bashrc" "$HOME/.profile" "$HOME/.zshrc" "$HOME/.bash_profile"; do
    case "$rc" in
      */.zshrc) [ -f "$rc" ] || [ "$(basename "${SHELL:-sh}")" = zsh ] || continue ;;
      */.bash_profile) [ -f "$rc" ] || continue ;;
    esac
    if ! grep -qs 'sphinx/shell.sh' "$rc"; then
      printf '\n%s\n' "$LINE" >> "$rc"
    fi
  done
  say "Установлено: $BIN/sphinx"

  if [ -n "${SPHINX_NO_START:-}" ] && [ -z "$WAS_ON" ]; then
    say "Включить: sphinx on (в новом окне терминала)"
    return 0
  fi
  if [ -r /dev/tty ] && ( : </dev/tty ) 2>/dev/null; then
    "$BIN/sphinx" on </dev/tty || true
  else
    "$BIN/sphinx" on || true
  fi
  say ""
  say "Готово. Открой новое окно терминала (или выполни:  . $CFG/shell.sh ) — в нём всё пойдёт через Сфинкс."
  say "Команды: sphinx status · sphinx check · sphinx off · sphinx on"
}

sphinx_install "$@"
