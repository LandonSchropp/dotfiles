# Agent Instructions

**REQUIRED:** Read `README.md` before doing anything else. It documents the repository's purpose, setup, and commands.

## Repository Overview

This is a personal dotfiles repository for setting up a macOS development environment. It contains configuration files and setup scripts for various development tools including Neovim, Zsh, and other command-line utilities.

## Tool Configuration

### Development Tools Configuration

- **Runtime versions**: Managed by `mise` (configured in `config/mise/config.toml`)
- **Package installation**: Homebrew packages defined in `Brewfile`
- **Dotfile linking**: Uses `rcup` to symlink configuration files

### Neovim Setup

The Neovim configuration is based on AstroNvim with extensive customization:

- **Base**: AstroNvim template with custom plugin configurations
- **Plugins**: Located in `config/nvim/lua/plugins/` - each plugin has its own config file
- **Mappings**: Modular system in `config/nvim/lua/mappings/` with 14+ specialized mapping modules (ai, buffers, comments, files, find, git, language-tools, search-replace, test, text, ui, yank, etc.)
- **Utilities**: Common functions in `config/nvim/lua/utilities/` for LSP, snippets, strings, tables
- **Snippets**: Language-specific snippets organized in `config/nvim/lua/snippets/`
- **Initialization**: `config/nvim/init.lua` bootstraps Lazy.nvim
- **Setup**: `config/nvim/lua/lazy_setup.lua` configures AstroNvim

## Repository Structure

```
bin/                    # Scripts for setting up and maintaining this repo (not on PATH)
config/                 # Symlinked to ~/.config (XDG_CONFIG_HOME)
  ├── nvim/             # Neovim configuration (AstroNvim-based)
  │   ├── lua/
  │   │   ├── plugins/  # Custom plugin configurations
  │   │   └── snippets/ # Code snippets by language
  │   └── init.lua      # Neovim entry point
  ├── mise/             # Runtime version manager config
  └── zsh/              # Zsh configuration files
instructions/           # How agents configure settings that have no script
local/                  # Symlinked to ~/.local (XDG_DATA_HOME / XDG_BIN_HOME)
  ├── bin/              # Binstubs for purpose-built utilities, on PATH
  └── share/            # Purpose-built utility implementations, one folder each
zshrc                   # Main Zsh configuration
Brewfile                # Homebrew package definitions
```

## Key Configuration Files

- `Brewfile`: Defines all Homebrew packages and applications to install
- `config/mise/config.toml`: Runtime versions for languages (Node, Ruby, Python, etc.)
- `config/nvim/lua/plugins/astrocore.lua`: Core Neovim options and mappings
- `zshrc`: Main Zsh shell configuration with Oh My Zsh setup

## Development Workflow

1. **Making changes**: Edit configuration files directly in their respective directories
2. **Applying changes**: Run the appropriate setup script, or `bin/set-up-rcup` to relink dotfiles
3. **Testing Neovim changes**: Restart Neovim or use `:Lazy reload` for plugin changes
4. **Package updates**: Edit `Brewfile` and run `brew bundle` to install new packages

## Architecture Details

### Git Integration

- Custom Git commands in `config/git/bin/`
- Git configuration and global ignore patterns in `config/git/`

### System Automation

- LaunchAgent services in `Library/LaunchAgents/` for system automation
- Karabiner keyboard remapping configuration in `config/karabiner/karabiner.json`

### PATH

Every zsh, interactive or not, has Homebrew, mise, pnpm and `~/.local/bin` on PATH. Commands that apps and launch agents run through zsh can call those tools by name, without setting PATH or using absolute paths. Set PATH only for commands that run without zsh, such as yabai's signal actions. To add a directory, add it to `zshenv_path` in `zshenv`.

### Purpose-Built Utilities

Some tasks are too involved for a single script but not substantial enough to warrant their own repository. These live in `local/share/<name>/`: one file per utility, plus any shared support code and data. These are symlinked to `~/.local/share/<name>` (`$XDG_DATA_HOME`). Each command is exposed on `PATH` by symlinking it into `local/bin/`. Because `local` is rcup-linked to `~/.local`, these symlinks land in `~/.local/bin`, which is on `PATH` via `XDG_BIN_HOME` — no extra wiring needed.

This is distinct from `bin/`, which only holds scripts for setting up and maintaining this repository itself (`set-up-*`). Those are invoked by path from within the repo and are never exposed on `PATH`.

### Development Tools

- **mise**: Runtime version management for multiple languages (Node, Ruby, Python, etc.) configured in `config/mise/config.toml`
- **rcm**: Dotfile symlinking — most files in this repo are automatically symlinked to the home directory by `rcup`. After adding or modifying files, run `bin/set-up-rcup` to update symlinks. It also accepts repository-relative paths under the entries it links (`bin/set-up-rcup config/nvim`) to link only part of the tree. **Never run bare `rcup`.**
- **rcm tags**: Machine-specific files live in `tag-<name>/` directories and are only linked when `set-up-rcup` passes `-t <name>`. Currently: `tag-work/` for work computers, `tag-personal/` for all others. `set-up-rcup` asks `is-work-computer` and selects the correct tag. When updating Claude settings, always evaluate both `tag-work/claude/settings.json` and `tag-personal/claude/settings.json` and apply changes to whichever files are appropriate.
- **Brewfile**: Comprehensive package definitions including development tools, CLI utilities, and applications
- **macOS settings:** `bin/set-up-macos` writes System Settings with `defaults`, which can't validate keys, and macOS renames them without notice. Before running it on a new Mac, update it on a Mac that's already configured: read each key's current value with `defaults read` and update the script to match. Each comment names the System Settings control its key maps to; when a key no longer exists, toggle that control and diff `defaults read` before and after to find its replacement. The script refuses to run when it hasn't been committed in three months.
- **Launch agents:** For LaunchAgent plists, also run `set-up-launchd` to load the services.
- **Ruby gems:** There's no Gemfile. Scripts declare their gems with inline Bundler, and each spec sits beside its script as `<name>-spec.rb`, declaring RSpec the same way. Run a spec with `ruby <name>-spec.rb`.
- **RuboCop:** Run `rubocop` directly, not through Bundler. mise installs it and `rubocop-shopify` with every Ruby through the Ruby postinstall hook in `config/mise/config.toml`.

## Important Notes

- Before configuring anything a file in `instructions/` covers, read it and make the Mac match it
- The repository uses `rcm` (rcup) for dotfile management, not manual symlinks
- Neovim configuration is heavily customized on top of AstroNvim
- All setup scripts are idempotent and can be run multiple times safely
- The `mise` tool manages runtime versions for multiple programming languages

## Symbolic Links

**CRITICAL**: When editing dotfiles or configuration files, ALWAYS edit the files directly in this repository (`~/.dotfiles/`), NOT their symlinked locations in the home directory. The `rcup` tool automatically creates symlinks from this repository to the appropriate locations in the home directory, prepending dots to directory names as needed.

For example:

- Edit `~/.dotfiles/zshrc` (NOT `~/.zshrc`)
- Edit `~/.dotfiles/config/nvim/init.lua` (NOT `~/.config/nvim/init.lua`)

After making changes, run `bin/set-up-rcup` to update the symlinks if needed. Never run bare `rcup`.
