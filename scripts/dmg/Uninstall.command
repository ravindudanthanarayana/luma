#!/bin/bash
# Removes Luma and everything it stored on this Mac.
APP="/Applications/Luma.app"
ID="local.luma.Luma"
echo "This removes Luma, its Always Protect list, history and settings."
read -r -p "Continue? [y/N] " answer
[[ "$answer" == [yY]* ]] || { echo "Nothing was removed."; exit 0; }

osascript -e "tell application id \"$ID\" to quit" >/dev/null 2>&1
sleep 1
[[ -d "$APP" ]] && rm -rf "$APP" && echo "Removed the app."
rm -rf "$HOME/Library/Application Support/Luma"
defaults delete "$ID" >/dev/null 2>&1
rm -f "$HOME/Library/Preferences/$ID.plist"
rm -rf "$HOME/Library/Caches/$ID" "$HOME/Library/HTTPStorages/$ID" \
       "$HOME/Library/Saved Application State/$ID.savedState"
echo "Removed its data and settings. Done."
