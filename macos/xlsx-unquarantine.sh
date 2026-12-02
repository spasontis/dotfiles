#!/bin/sh
# Снимает карантинную пометку com.apple.quarantine со скачанных .xlsx в ~/Downloads.
# Запускается службой launchd macos/xlsx-unquarantine.plist при каждом изменении
# каталога. Причина: браузер помечает каждую загрузку, и macOS на каждом .xlsx
# показывает окно «Apple не удалось подтвердить, что файл не содержит
# вредоносного ПО» (счета CRM, 02.12.2026). Только .xlsx: макросов в нём нет,
# .xlsm и прочие форматы не трогаются.
dir="$HOME/Downloads"
strip() {
    for f in "$dir"/*.xlsx "$dir"/*.XLSX; do
        [ -f "$f" ] || continue
        xattr -p com.apple.quarantine "$f" >/dev/null 2>&1 || continue
        xattr -d com.apple.quarantine "$f" && echo "$(date '+%F %T') $f"
    done
}
strip
# Браузер дописывает файл и метки чуть позже переименования — второй проход.
sleep 3
strip
