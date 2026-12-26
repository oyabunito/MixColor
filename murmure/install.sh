#!/bin/bash
# Compile Murmure et l'installe dans Applications.
set -euo pipefail
cd "$(dirname "$0")"

if [[ "$(uname)" != "Darwin" ]]; then
    echo "Murmure ne fonctionne que sur Mac." >&2
    exit 1
fi
if ! xcode-select -p >/dev/null 2>&1; then
    echo "Il manque les outils de développement d'Apple (gratuits)."
    echo "Accepte la fenêtre qui s'ouvre, attends la fin, puis relance ce script."
    xcode-select --install
    exit 1
fi

./build.sh

folder="/Applications"
[[ -w "$folder" ]] || { folder="$HOME/Applications"; mkdir -p "$folder"; }
osascript -e 'if application id "local.murmure.app" is running then tell application id "local.murmure.app" to quit' >/dev/null 2>&1 || true
sleep 1
rm -rf "$folder/Murmure.app"
cp -R dist/Murmure.app "$folder/"

# La signature change à chaque compilation : l'ancienne autorisation de Murmure ne vaut plus rien.
tccutil reset Accessibility local.murmure.app >/dev/null 2>&1 || true

open "$folder/Murmure.app"
echo
echo "Murmure est installé dans $folder. Son icône est dans la barre des menus."
echo "Autorise le micro, puis coche Murmure dans Réglages > Confidentialité > Accessibilité."
