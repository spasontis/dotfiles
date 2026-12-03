#!/bin/bash
# Заслон закрытого сейфа для Claude Code: хук UserPromptSubmit, PreToolUse и
# SessionStart, стоит в каждом из них первым.
#
# ПРОТОКОЛ (правила агента, хуки-заслоны, навыки, документация контуров) живёт
# в сейфе Keyer `work`, а `~/Developer/spasontis/protocol` — ссылка на его
# точку монтирования. Сейф закрыт — ссылка битая, и без этого файла Claude Code
# продолжает работу: правила не загружены, хуки падают с ошибкой «нет файла»,
# которая работу не останавливает, то есть заслоны выключаются молча.
# Поэтому сам заслон лежит вне сейфа, в dotfiles.
#
# Закрыт сейф — код 2: запрос владельца и вызов любого инструмента отклоняются.
# Пропускается одна команда — открытие сейфа (`keyer open work`): по общим
# правилам касание ключа просит сам агент.
#
# PROTOCOL_DIR переопределяет путь для проверки заслона без закрытия сейфа.

dir="${PROTOCOL_DIR:-$HOME/Developer/spasontis/protocol}"
[ -r "$dir/CLAUDE.md" ] && exit 0

input="$(cat)"
event="" tool="" cmd=""
if command -v jq >/dev/null 2>&1; then
  event="$(printf '%s' "$input" | jq -r '.hook_event_name // empty' 2>/dev/null)"
  tool="$(printf '%s' "$input" | jq -r '.tool_name // empty' 2>/dev/null)"
  cmd="$(printf '%s' "$input" | jq -r '.tool_input.command // empty' 2>/dev/null)"
fi

if [ "$tool" = Bash ]; then
  trimmed="$(printf '%s' "$cmd" | sed -E 's/^[[:space:]]+//; s/[[:space:]]+$//')"
  if printf '%s' "$trimmed" | grep -qE '^(/opt/keyer/bin/|(~|\$HOME|/Users/[^/ ]+|/home/[^/ ]+)/\.local/bin/)?keyer open work( --if-closed)?$'; then
    exit 0
  fi
fi

msg="ВНИМАНИЕ: сейф work закрыт — правила агента, заслоны и документация контуров недоступны. Вставь YubiKey и открой сейф: keyer open work (бинарник: /opt/keyer/bin/keyer, ссылка ~/.local/bin/keyer)"

# Общение с агентом не блокируем: запрос владельца проходит, агент получает
# предупреждение в контекст. Закрыты только инструменты (PreToolUse).
if [ "$event" = UserPromptSubmit ] || [ "$event" = SessionStart ]; then
  printf '%s (агенту: инструменты закрыты, кроме `keyer open work`; отвечать владельцу можно)\n' "$msg"
  exit 0
fi

if [ "$event" = PreToolUse ]; then
  msg="$msg (агенту: единственная разрешённая команда — \`keyer open work --if-closed\`, касание просит она сама; иначе остановиться и сказать владельцу)"
fi
printf '%s\n' "$msg" >&2
exit 2
