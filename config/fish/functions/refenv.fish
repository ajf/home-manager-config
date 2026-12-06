function refenv --description 'Refresh desktop environment from the current tmux session'
    if not set -q TMUX
        echo 'refenv: run this inside tmux' >&2
        return 1
    end

    set -l environment (command tmux show-environment)
    or return 1

    for name in DISPLAY WAYLAND_DISPLAY XAUTHORITY DBUS_SESSION_BUS_ADDRESS XDG_CURRENT_DESKTOP XDG_SESSION_TYPE
        set -l entry (string match -- "$name=*" $environment)
        if test (count $entry) -eq 1
            set -gx $name (string replace -- "$name=" '' "$entry")
        else if contains -- "-$name" $environment
            set -e $name
        end
    end
end
