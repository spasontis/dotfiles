#!/usr/bin/env bash
# Команда `protocol` в PATH оболочки агента и владельца. Ставится симлинком
# ~/.local/bin/protocol. Сам bin/protocol вычисляет корень по своему пути,
# поэтому прямой симлинк на него не годится: здесь обёртка.
# Основание: ревизия ОПТИМИЗАЦИИ 08.12.2026, агент не находил `protocol`.
exec bash "$HOME/Developer/spasontis/protocol/bin/protocol" "$@"
