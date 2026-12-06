function hm --description 'Switch home-manager from the local dotfiles checkout'
    # The identity flake pins dotfiles to a github rev; iterate on the
    # local checkout by overriding that input (pure, no lock rewrite).
    # Both paths are substituted in by modules/fish.nix from
    # dotfiles.identityPath and dotfiles.path -- this file is a template.
    home-manager switch --flake '@identityPath@' \
        --override-input dotfiles 'path:@dotfilesPath@' $argv
end
