# My dotfiles

## Create your own dotfiles tracking

1. Create an empty github repo, note the `<git_repo_url>`
2. Run :

```sh
# init the repo
git init --bare ${HOME}/.dotfiles
# ignore everything to avoid accidentally committing things
echo "*" >> ${HOME}/.dotfiles/info/exclude
# an alias for the current session
alias dotfiles='/usr/bin/git --git-dir=${HOME}/.dotfiles/ --work-tree=${HOME}'
# configure the repo to not show untracked files
dotfiles config --local status.showUntrackedFiles no
# add the git remote
dotfiles remote add origin <git_repo_url>
# create an empty readme, if you use gitlab, the README file must be stored in the home.
mkdir -p ~/.github
touch ~/.github/README.md
# add the files (`-f` to force add as we exclude everything)
dotfiles add -f ~/.github/README.md
dotfiles commit -m "add readme"
dotfiles push -u origin main
# all good :-)
```

## Restore the dotfiles on a new machine

Install `git` and configure your name, email and SSH public key first.

```sh
curl -Ls https://raw.github.com/gmolveau/dotfiles/main/bin/dotfiles-install.sh | bash
```

The installer :
- clones the dotfiles
- clones the git-backed zsh plugins (`zsh-autosuggestions`, `zsh-completions`, `zsh-syntax-highlighting`) into `~/.zsh/plugins/`. 

This setup no longer uses oh-my-zsh: external plugins are
sourced directly from `~/.zsh/plugins/` in `.zshrc`.

To update the git-backed plugins later, run `zsh-plugins-update` (stored in `~/bin`).
