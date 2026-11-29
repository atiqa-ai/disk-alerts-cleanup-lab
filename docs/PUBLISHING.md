# Publish to the existing GitHub repository

**Target:** `https://github.com/atiqa-ai/disk-alerts-cleanup-lab`. The consolidated ZIP is a **repository source package**, not a Git bundle. It does not preserve your existing commit history; apply it into a **fresh clone** so history and any existing files can be reviewed before committing.

## 1. Clone the existing repository (physical host)

```bash
mkdir -p ~/projects
cd ~/projects
gh repo clone atiqa-ai/disk-alerts-cleanup-lab disk-alerts-cleanup-lab
git -C disk-alerts-cleanup-lab status --short
```

If you already have a working clone with local edits, commit or back up those changes before applying this package.

## 2. Overlay the package **after review**

Extract the ZIP, then copy the project directory's **contents** into the cloned directory. The ZIP includes a minimal fixture `Dockerfile` because the original repository Dockerfile was unavailable to this package assembly; **retain your existing Dockerfile if it is the actual tested file**.

```bash
cd ~/projects
python3 -m zipfile -e ~/Downloads/disk-alerts-cleanup-github-repo.zip /tmp
# Preview each overwrite before copying.
diff -qr /tmp/disk-alerts-cleanup-github-repo disk-alerts-cleanup-lab || true
# Suggested copy after reviewing differences; use cp -an to avoid replacing existing files.
cp -an /tmp/disk-alerts-cleanup-github-repo/. disk-alerts-cleanup-lab/
```

`cp -an` does **not** replace existing files. If you need intentional updates to `.github/workflows/` or scripts already present, compare and copy those exact files manually. Confirm working-tree status before committing:

```bash
cd ~/projects/disk-alerts-cleanup-lab
git status --short
git diff --stat
git diff -- .github/workflows
```

## 3. Validate and check secrets

```bash
sudo python3 -m unittest discover -s tests -p 'test_*.py' -v
find bin scripts acceptance -type f \( -name '*.sh' -o -name 'disk-lab-cleanup' \) -exec bash -n {} \;
git status --short
# Only prints matches for review; do not paste secret values into shared logs.
git diff --cached --check
```

Ensure no incoming webhook URL, `.credentials`, `.runner`, environment secrets, backups or local machine logs are tracked. `.gitignore` cannot remove a secret that was already tracked: inspect `git ls-files` and untrack sensitive files before any push.

## 4. Open a reviewable pull request

```bash
git switch -c feat/disk-alerts-cleanup-complete
git add README.md Dockerfile bin config scripts acceptance tests docs .github .gitignore .gitattributes .editorconfig
git diff --cached --stat
git diff --cached --check
git commit -m "feat: add disk monitoring and guarded cleanup lab"
git push -u origin feat/disk-alerts-cleanup-complete
gh pr create --base main --head feat/disk-alerts-cleanup-complete \
  --title "Complete disk alerts and safe cleanup lab" \
  --body "Adds the monitored alert rules, guarded cleanup code, role-specific setup, acceptance tooling, operational runbook and verified lab evidence. No webhook secrets are included."
```

If a branch already exists, use a unique branch name; if Git reports conflicts, resolve them deliberately rather than force pushing. The PR remains subject to code review and GitHub Actions checks.

## Verification after publishing

- Confirm no secrets in the GitHub file browser or Actions logs.
- Confirm both self-hosted workflow definitions still use `workflow_dispatch`.
- Confirm `repository-checks.yml` passes on GitHub-hosted runners.
- Do not rerun disk-fill tests to validate a documentation-only change.
