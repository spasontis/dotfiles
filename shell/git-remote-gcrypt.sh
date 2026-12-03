#!/usr/bin/env bash
# Обёртка git-remote-gcrypt: один вызов gcrypt на репозиторий в каждый момент.
#
# Ставится симлинком ~/.local/bin/git-remote-gcrypt; каталог стоит в PATH раньше
# Homebrew и /usr/bin, поэтому git находит обёртку, а она — настоящий gcrypt
# дальше по PATH.
#
# Причина. gcrypt 1.5 держит промежуточное дерево удалённого в одной общей
# ссылке refs/gcrypt/gitception+ и удаляет её в конце каждого вызова, fetch и
# push. Два вызова внахлёст: первый удаляет ссылку, второй кладёт свой пакет в
# пустое дерево и отправляет его с -f, остальные пакеты на сервере пропадают, а
# манифест продолжает на них ссылаться. Кроме того, gcrypt пушит всегда
# принудительно; проверка перемотки в хуке pre-push читает удалённый в начале
# вызова, и без замка два пуша внахлёст проходят её оба, последний затирает
# первый. Так 02.12.2026 на GitHub выпали 18 из 27
# пакетов ПРОТОКОЛа и потерялся коммит захвата. Разбор — protocol/Архив/2026-12/2026-12-03,
# «Пуш ПРОТОКОЛа — разбор: GitHub-копия потеряла 18 пакетов при одновременных
# пушах, 03.12.2026».
#
# Блокировка — flock на файл gcrypt.lock в общем каталоге git репозитория,
# ожидание до GCRYPT_LOCK_WAIT секунд (по умолчанию 300). Настоящий gcrypt
# запускается дочерним процессом без дескриптора блокировки: иначе его унаследует
# ssh ControlMaster, который живёт после пуша, и блокировка не снимется.
# Между машинами блокировка не действует.

set -u

self="$(readlink -f "$0" 2>/dev/null || printf '%s' "$0")"

real=""
IFS=: read -r -a dirs <<<"$PATH"
for d in "${dirs[@]}"; do
  c="$d/git-remote-gcrypt"
  [ -x "$c" ] || continue
  [ "$(readlink -f "$c" 2>/dev/null || printf '%s' "$c")" = "$self" ] && continue
  real="$c"; break
done
[ -n "$real" ] || { echo "ОШИБКА: git-remote-gcrypt не найден в PATH дальше обёртки" >&2; exit 1; }

# Вложенный вызов под уже взятой блокировкой — без повторного ожидания.
[ -n "${GCRYPT_LOCK_HELD:-}" ] && exec "$real" "$@"

gitdir="$(git rev-parse --git-common-dir 2>/dev/null)" || gitdir=""
[ -n "$gitdir" ] && [ -d "$gitdir" ] || exec "$real" "$@"

exec 9>>"$gitdir/gcrypt.lock" || exec "$real" "$@"
perl -MFcntl=:flock -e '
  open(my $f, ">&=", 9) or die "fd 9: $!\n";
  exit 0 if flock($f, LOCK_EX | LOCK_NB);
  print STDERR "gcrypt: другой вызов gcrypt в этом репозитории, жду до $ARGV[0] с\n";
  local $SIG{ALRM} = sub { die "gcrypt: блокировка не освободилась за $ARGV[0] с\n" };
  alarm $ARGV[0]; flock($f, LOCK_EX) or die "flock: $!\n"; alarm 0;
' "${GCRYPT_LOCK_WAIT:-300}" || exit 1

GCRYPT_LOCK_HELD=1 "$real" "$@" 9>&-
