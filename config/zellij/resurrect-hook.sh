#!/bin/sh

case "$RESURRECT_COMMAND" in
    nvim|*/nvim)
        # Neovim mit anschließender Shell wiederherstellen
        printf '%s\n' "$HOME/.config/zellij/nvim-then-shell.sh"
        ;;
    *)
        # Alle anderen Programme unverändert lassen
        printf '%s\n' "$RESURRECT_COMMAND"
        ;;
esac
