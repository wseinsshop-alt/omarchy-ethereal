for file in "$HOME"/.local/share/applications/*.desktop; do
  [[ -f "$file" && ! -L "$file" ]] || continue
  grep -Eiq '^Exec=.*steam://(rungameid|run)/[0-9]+' "$file" || continue
  grep -qx 'NoDisplay=true' "$file" && continue
  sed -i '/^NoDisplay=/d; /^\[Desktop Entry\]$/a NoDisplay=true' "$file"
done
