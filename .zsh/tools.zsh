# fzf history setup 
source <(fzf --zsh)

# zoxide
eval "$(zoxide init --cmd cd zsh)"

# nvm config
nvm() {
    unfunction nvm
    [ -s "$NVM_DIR/nvm.sh" ] && . "$NVM_DIR/nvm.sh"
    [ -s "$NVM_DIR/bash_completion" ] && \. "$NVM_DIR/bash_completion"  # This loads nvm bash_completion
    nvm "$@"
}


# fnm shell setup
if command -v fnm &> /dev/null; then 
    eval "$(fnm env --use-on-cd --shell zsh)"
fi
