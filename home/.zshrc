export PATH="$HOME/.local/bin:$PATH" EDITOR=nvim
HISTFILE=~/.zsh_history HISTSIZE=10000 SAVEHIST=10000
setopt HIST_IGNORE_ALL_DUPS HIST_IGNORE_SPACE SHARE_HISTORY AUTO_CD
bindkey -e
bindkey '^[[H' beginning-of-line
bindkey '^[[F' end-of-line; bindkey '^[[3~' delete-char; bindkey '^[[1;5C' forward-word; bindkey '^[[1;5D' backward-word
autoload -Uz compinit && compinit
zstyle ':completion:*' menu select
zstyle ':completion:*' matcher-list 'm:{a-zA-Z}={A-Za-z}'
alias ls='eza --icons=auto' ll='eza -lah --icons=auto' grep='grep --color=auto' update='yay -Syu'
source <(fzf --zsh)
eval "$(zoxide init zsh)"
eval "$(oh-my-posh init zsh --config ~/.config/ohmyposh/rice.toml)"
source /usr/share/zsh/plugins/zsh-autosuggestions/zsh-autosuggestions.zsh
source /usr/share/zsh/plugins/zsh-syntax-highlighting/zsh-syntax-highlighting.zsh
