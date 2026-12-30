#!/usr/bin/env bash
# Shared config validation sections used by validate-config*.sh.
# Sourcing scripts are expected to source validate-common.sh first.

validate_config_dotfiles() {
    section 'Dotfiles'
    check_clone_path dotfiles-nvim "$HOME/.config/nvim"
    check_clone_path dotfiles-fastfetch "$HOME/.config/fastfetch"
    check_clone_path dotfiles-btop "$HOME/.config/btop"
    check_clone_path dotfiles-zellij "$HOME/.config/zellij"
    check_clone_path dotfiles-tmux "$HOME/.config/tmux"
    check_clone_path dotfiles-oh-my-posh "$HOME/.config/oh-my-posh"
    check_clone_path dotfiles-zsh "$HOME/.config/zsh"
    check_path dotfiles-ghostty-entry "$HOME/.config/ghostty/config"
    check_clone_path dotfiles-ghostty-themes "$HOME/.config/ghostty/themes"
    if grep -q "config/ghostty/base.conf" "$HOME/.config/ghostty/config" 2>/dev/null; then
        pass dotfiles-ghostty-includes 'entry config-file-includes the clone base'
    else
        fail dotfiles-ghostty-includes 'expected config-file base.conf in ~/.config/ghostty/config'
    fi
    check_clone_path dotfiles-opencode-agents "$HOME/.config/opencode/AGENTS.md"
    check_clone_path dotfiles-opencode-commands "$HOME/.config/opencode/commands"
    check_clone_path dotfiles-opencode-jsonc "$HOME/.config/opencode/opencode.jsonc"
    check_clone_path dotfiles-opencode-skills "$HOME/.config/opencode/skills"
    check_clone_path dotfiles-opencode-cli "$HOME/.config/opencode/cli.json"
    check_clone_path zshrc "$HOME/.zshrc"
    check_clone_path zshenv "$HOME/.zshenv"
    check_clone_path vimrc "$HOME/.vimrc"
    check_clone_path npmrc "$HOME/.npmrc"
    check_clone_path cargo-config "$HOME/.cargo/config.toml"
    # pip.conf and uv.toml flow through the whole-dir ~/.config links.
    check_clone_path pip-conf "$HOME/.config/pip/pip.conf"
    check_clone_path uv-toml "$HOME/.config/uv/uv.toml"
    # 7-day package supply-chain cooldowns from dotfiles (issue #23): each
    # tool's config must not just exist but carry its cooldown key.
    if grep -q "min-release-age=7" "$HOME/.npmrc" 2>/dev/null; then
        pass npmrc-cooldown '7-day supply-chain cooldown in ~/.npmrc'
    else
        fail npmrc-cooldown 'expected min-release-age=7 in ~/.npmrc'
    fi
    if grep -q "global-min-publish-age" "$HOME/.cargo/config.toml" 2>/dev/null; then
        pass cargo-cooldown '7-day supply-chain cooldown in ~/.cargo/config.toml'
    else
        fail cargo-cooldown 'expected global-min-publish-age in ~/.cargo/config.toml'
    fi
    if grep -q "uploaded-prior-to" "$HOME/.config/pip/pip.conf" 2>/dev/null; then
        pass pip-cooldown '7-day supply-chain cooldown in ~/.config/pip/pip.conf'
    else
        fail pip-cooldown 'expected uploaded-prior-to in ~/.config/pip/pip.conf'
    fi
    if grep -q "exclude-newer" "$HOME/.config/uv/uv.toml" 2>/dev/null; then
        pass uv-cooldown '7-day supply-chain cooldown in ~/.config/uv/uv.toml'
    else
        fail uv-cooldown 'expected exclude-newer in ~/.config/uv/uv.toml'
    fi
    check_path bashrc "$HOME/.bashrc"
}

validate_config_tmux() {
    section 'Tmux'
    check_path tmux-tpm "$HOME/.tmux/plugins/tpm/tpm"
    check_path tmux-plugin-resurrect "$HOME/.tmux/plugins/tmux-resurrect"
    check_path tmux-plugin-continuum "$HOME/.tmux/plugins/tmux-continuum"
    check_clone_path tmux-config "$HOME/.config/tmux/tmux.conf"
    if [[ -e "$HOME/.tmux.conf" ]]; then
        fail tmux-shim-retired "$HOME/.tmux.conf should not exist"
    else
        pass tmux-shim-retired 'tmux reads ~/.config/tmux/tmux.conf'
    fi
}

validate_config_home() {
    section 'Home layout'
    check_path screenshots-dir "$HOME/Pictures/Screenshots"
    check_path projects-personal "$HOME/Projects/personal"
    check_path hacking-dir "$HOME/Hacking"
}

validate_config_git() {
    section 'Git'
    check_clone_path gitconfig "$HOME/.gitconfig"
    check_path gitconfig-local "$HOME/.gitconfig.local"
    credential_helper="/usr/share/doc/git/contrib/credential/libsecret/git-credential-libsecret"
    # --includes is required: ~/.gitconfig is the shared clone symlink and
    # carries [include] ~/.gitconfig.local, where the helper is configured.
    # An explicit --global read ignores include directives by default.
    if [[ -x "$credential_helper" ]]; then
        check_path git-credential-libsecret "$credential_helper"
        if git config --global --includes --get credential.helper 2>/dev/null | grep -Fq "$credential_helper"; then
            pass git-credential-helper 'ready for next commit (name and PAT at push)'
        else
            fail git-credential-helper "git config --global credential.helper $credential_helper"
        fi
    else
        if git config --global --includes --get credential.helper 2>/dev/null | grep -q .; then
            pass git-credential-helper "$(git config --global --includes --get credential.helper 2>/dev/null)"
        else
            fail git-credential-helper 'git credential.helper not set'
        fi
    fi
}

validate_config_ufw() {
    if ! command -v ufw >/dev/null 2>&1 || ! command -v iptables >/dev/null 2>&1; then
        pass ufw-active 'optional (ufw/iptables unavailable)'
        return 0
    fi
    if ! sudo iptables -t filter -S >/dev/null 2>&1; then
        pass ufw-active 'optional (iptables filter table not usable)'
        return 0
    fi
    if sudo ufw status 2>/dev/null | grep -qi 'Status: active'; then
        pass ufw-active 'ufw enabled'
    else
        fail ufw-active 'ufw status active'
    fi
}

validate_config_system_core() {
    check_path logind-lid /etc/systemd/logind.conf.d/50-lid.conf
    check_path sysctl-keepalive /etc/sysctl.d/99-tcp-keepalive.conf
    if command -v systemctl >/dev/null 2>&1 && systemctl is-enabled dnf-automatic.timer >/dev/null 2>&1; then
        pass dnf-automatic-timer 'enabled'
    else
        pass dnf-automatic-timer 'optional (systemd/timer not available)'
    fi
    if [[ ! -f /etc/gdm/custom.conf ]]; then
        pass gdm-no-guest 'optional (GDM not installed)'
    elif grep -qE '^AllowGuest=false' /etc/gdm/custom.conf 2>/dev/null; then
        pass gdm-no-guest /etc/gdm/custom.conf
    else
        fail gdm-no-guest 'AllowGuest=false in /etc/gdm/custom.conf'
    fi
}

validate_config_system() {
    section 'System'
    validate_config_ufw
    validate_config_system_core
}
