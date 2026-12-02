-- Обёртка службы xlsx-unquarantine: macOS пускает в ~/Downloads только процесс,
-- которому дано разрешение «Файлы и папки → Загрузки», а фоновый /bin/sh из
-- launchd его не получает. Собирается в ~/Applications/XlsxUnquarantine.app
-- (README, «xlsx без карантина»); разрешение спрашивается при первом запуске.
do shell script "/bin/sh " & quoted form of (POSIX path of (path to home folder) & "dotfiles/macos/xlsx-unquarantine.sh") & " >> " & quoted form of (POSIX path of (path to home folder) & "Library/Logs/xlsx-unquarantine.log") & " 2>&1"
