# From the git-workspace README: fzf-pick a repo, open it in $EDITOR, then leave
# the shell there. `git workspace list` only reads the lockfile, so no token.
function open-project -d "Open a project"
    set filter "$argv"
    set chosen_project (git workspace list | fzf -q "$filter")
    if string length -q -- $chosen_project
        $EDITOR $GIT_WORKSPACE/$chosen_project
        pushd $GIT_WORKSPACE/$chosen_project
    end
end
