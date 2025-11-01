# Git Utilities

Small collection of Git-centric helper scripts. Each script adds a focused convenience feature that can be enabled individually.

## Scripts

### create-pr-on-first-push
- **Goal**: Open or create a GitHub pull request automatically the first time you push a new branch.
- **How it works**: The script wraps `git push`, detects the first successful push of a branch (the server reports `[new branch]`), and then:
  - runs `gh pr create --fill --web` when the GitHub CLI is available and no PR exists yet, or
  - opens the “new pull request” page for the pushed branch in your default browser.
- **Setup**:
  1. Clone or download this repository somewhere on your machine.
  2. Source the script from your shell profile, for example add the following to `~/.zshrc` or `~/.bashrc`:
     ```sh
     # Git script to create a PR on the first push of a new branch
     source ~/Documents/Projects/git-utilities/create-pr-on-first-push.sh
     ```
  3. Reload your shell configuration (`source ~/.zshrc`) or open a new terminal.
- **Usage**: After setup, use `git push` as usual. When you push a brand-new branch that reaches GitHub for the first time, the PR flow will open automatically. Subsequent pushes to the same branch behave normally.

## Contributing

Feel free to add more scripts under the project root. Please document any new script by adding a section under “Scripts” that covers purpose, setup, and usage.
