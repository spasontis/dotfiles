#!/bin/sh
# Хук Claude Code: состояние разговора в опцию панели tmux @claude_state.
# Строка окон tmux (window-status-format в tmux/.tmux.conf) красит по ней
# название окна. Агент для этого ничего не делает: хуки запускает сам
# Claude Code, один вызов tmux на событие.
#
# Аргумент — состояние:
#   busy   работает (запрос принят, инструмент отработал)
#   ask    ждёт решения: разрешение, вопрос, выход из плана, сбой хода
#   done   ход закончен, ждёт следующего запроса
#   idle   простой ввода (уведомление idle_prompt): done, только если
#          в панели уже стоит busy или ask. Ловит прерывание по Esc, после
#          которого Stop не приходит. Пустая сессия (старт, /clear) опции не
#          имеет и цвета не получает: Claude шлёт idle_prompt и после /clear.
#   clear  начало сессии, /clear, выход: опция снимается
# Какое событие какое состояние ставит — в README, раздел про этот хук.
#
# Панель берётся из TMUX_PANE: Claude Code наследует его от оболочки панели,
# хук — от Claude Code. Вне tmux скрипт ничего не делает.
#
# stdin дочитывается: Claude Code пишет туда JSON события, и выход без
# чтения при большом ответе инструмента обрывал бы ему запись.
cat >/dev/null 2>&1
[ -n "$TMUX_PANE" ] || exit 0
command -v tmux >/dev/null 2>&1 || exit 0
case "$1" in
  busy|ask|done) tmux set -p -t "$TMUX_PANE" @claude_state "$1" 2>/dev/null ;;
  idle)
    case "$(tmux show -p -v -t "$TMUX_PANE" @claude_state 2>/dev/null)" in
      busy|ask) tmux set -p -t "$TMUX_PANE" @claude_state done 2>/dev/null ;;
    esac ;;
  clear) tmux set -p -u -t "$TMUX_PANE" @claude_state 2>/dev/null ;;
esac
exit 0
