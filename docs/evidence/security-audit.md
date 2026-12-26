# Sensitive-information audit

Audit performed before staging/publication. Scope: complete assignment directory,
Git index, Git history and intended release assets.

## Excluded material

- `certificates/` is ignored and contains generated `ca.key` / `server.key` only
  locally with mode 0600. `ca.key` is never mounted into Nginx.
- `.env` is ignored; `.env.example` contains only non-secret host ports.
- No `/etc/letsencrypt/accounts`, `archive`, `live`, renewal state or ACME account
  material exists under the assignment directory.
- No SSH private key, Docker socket, DNS provider credential, token, password or
  personal registration credential is included in source or screenshots.
- No private key content is printed by evidence commands; certificate metadata only.

## Checks run

```bash
git status --short
git ls-files | grep -E '(^|/)(ca|server|privkey|.*\.key$|.*\.p12$|.*\.pfx$|\.env$)' || true
find . -type f \( -name '*.key' -o -name 'privkey.pem' -o -name '*.p12' -o -name '*.pfx' \) -not -path './certificates/*'
git grep -n -I -E 'gho_|github_pat_|BEGIN (RSA |EC |OPENSSH )?PRIVATE KEY|AWS_SECRET|api[_-]?key|token[=:]' -- ':!docs/evidence/security-audit.md' || true
git diff --cached --name-only
git log --all --oneline -- certificates .env
```

Generated keys exist only beneath ignored `certificates/`. The audit was repeated
against the staged index before committing; text pattern hits in the audit's own
regex examples are not credentials. Binary screenshots were visually reviewed;
only assignment-specific output is visible. No agent windows or unrelated
applications are captured. A post-push remote tree and complete anonymous Release
download check is implemented in `scripts/verify-publication.py`.

Git repository was initialized empty for this exercise. Before first commit,
`git rev-list --all` had no commits; after commit all history objects were scanned
for key/token patterns and generated certificate/environment paths. Publication
operations use normal tool execution/approval, not alternate credentials or bypass.
