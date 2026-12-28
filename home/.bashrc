# Omarchy environment (OMARCHY_PATH + PATH), needed even for non-interactive shells
[[ -r /usr/share/omarchy/default/bash/env-bootstrap ]] && source /usr/share/omarchy/default/bash/env-bootstrap

# If not running interactively, don't do anything else (leave this above the rc source)
[[ $- != *i* ]] && return

# All the default Omarchy aliases and functions
# (don't mess with these directly, just overwrite them here!)
source "$OMARCHY_PATH/default/bash/rc"

# Add your own exports, aliases, and functions here.
#
# Make an alias for invoking commands you use constantly
# alias p='python'

# Show Neofetch when opening a terminal
if [[ -t 1 && -x "$HOME/.local/bin/neofetch" ]]; then
  "$HOME/.local/bin/neofetch"
fi

# Use Ctrl+Z to interrupt foreground commands in interactive terminals.
if [[ -t 0 ]]; then
  stty -echoctl susp undef intr '^Z'
fi

if [[ -x "$HOME/zapret-discord-youtube-linux/service.sh" ]]; then
  alias zapret='cd "$HOME/zapret-discord-youtube-linux" && ./service.sh'
fi
