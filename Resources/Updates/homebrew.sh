#!/bin/bash
# Fixed, user-requested Homebrew actions. No clipboard, vault or Keychain access.
kclip_homebrew() {
    local action="$1" brew="$2" info latest installed outdated code type
    case "$action" in check|update) ;; *) echo 'Unknown update action.' >&2; return 2 ;; esac
    echo 'Refreshing Homebrew package information…'
    "$brew" update || return $?
    info=$(HOMEBREW_NO_AUTO_UPDATE=1 "$brew" info --json=v2 --cask SertacOnal/tap/kclip) || return $?
    latest=$(printf '%s' "$info" | /usr/bin/plutil -extract casks.0.version raw -o - -) || return $?
    type=$(printf '%s' "$info" | /usr/bin/plutil -type casks.0.installed -) || return $?
    case "$type" in
        string) installed=$(printf '%s' "$info" | /usr/bin/plutil -extract casks.0.installed raw -o - -) || return $? ;;
        "(any)") installed=null ;; # plutil represents JSON null as the any type.
        *) echo 'Invalid installed version in Homebrew response.' >&2; return 1 ;;
    esac
    printf '\nLatest Homebrew version: %s\nInstalled via Homebrew: %s\n' "$latest" "$installed"
    if [ "$action" = check ]; then
        if [ "$installed" = null ] || [ -z "$installed" ]; then
            echo 'This app is not managed by Homebrew. Update can adopt an identical manual installation.'
            return 0
        fi
        outdated=$(HOMEBREW_NO_AUTO_UPDATE=1 "$brew" outdated --json=v2 --cask SertacOnal/tap/kclip)
        code=$?
        # brew outdated returns 1 when the named package is outdated. Validate JSON before interpreting it.
        type=$(printf '%s' "$outdated" | /usr/bin/plutil -type casks - 2>/dev/null)
        if [ "$code" -gt 1 ] || [ "$type" != array ]; then
            echo 'Update check failed. See the Homebrew error above.' >&2; return 1
        fi
        if printf '%s' "$outdated" | /usr/bin/plutil -extract casks.0.name raw -o - - >/dev/null 2>&1; then
            echo 'An update is available. Use Update in kclip Settings to install it.'
        elif [ "$code" -eq 0 ]; then
            echo 'kclip is up to date.'
        else
            echo 'Update check failed; no valid result was returned.' >&2; return 1
        fi
    else
        if [ "$installed" = null ] || [ -z "$installed" ]; then
            HOMEBREW_NO_AUTO_UPDATE=1 "$brew" install --cask --adopt SertacOnal/tap/kclip || return $?
        else
            HOMEBREW_NO_AUTO_UPDATE=1 "$brew" upgrade --cask SertacOnal/tap/kclip || return $?
        fi
        echo 'Update finished. Opening kclip…'
        /usr/bin/open /Applications/kclip.app
    fi
}

kclip_mark_started() {
    local action="$1"
    case "$action" in check|update) ;; *) return 2 ;; esac
    # A receipt proves the shell actually started; LaunchServices callbacks alone do not.
    local receipt_dir="$HOME/Library/Caches/local.kclip.updates" receipt
    if [ -L "$receipt_dir" ]; then echo 'Invalid update status directory.' >&2; return 1; fi
    (umask 077; mkdir -p "$receipt_dir") || return 1
    receipt=$(mktemp "$receipt_dir/start.XXXXXX") || return 1
    printf '%s\n' "$action" > "$receipt" || return 1
    mv -f "$receipt" "$receipt_dir/$action.started" || return 1
}

kclip_terminal_action() {
    local brew action="$1" status
    kclip_mark_started "$action" || return $?
    export PATH=/opt/homebrew/bin:/usr/local/bin:/usr/bin:/bin:/usr/sbin:/sbin
    if [ -x /opt/homebrew/bin/brew ]; then brew=/opt/homebrew/bin/brew
    elif [ -x /usr/local/bin/brew ]; then brew=/usr/local/bin/brew
    else
        echo 'Homebrew was not found. Install it from https://brew.sh, then try again.'
        return 1
    fi
    kclip_homebrew "$action" "$brew"
    status=$?
    if [ "$status" -ne 0 ]; then
        echo
        echo 'The operation did not finish. Review the error above and retry from kclip Settings.'
        echo 'Your clipboard history and Keychain key were not deleted.'
        echo 'If kclip closed, reopen it from Applications.'
    fi
    return "$status"
}
