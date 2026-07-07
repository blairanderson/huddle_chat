---
name: bump
description: Release a new version of the huddle_chat gem — bump lib/huddle_chat/version.rb, roll CHANGELOG [Unreleased] into a version heading, update the README pinned tag, commit, tag, and push. Use whenever the user says "bump", "bump version", "release", "cut a release", or "ship a version".
argument-hint: 'e.g. /bump or /bump minor or /bump 0.4.0'
---

# Bump — release the huddle_chat gem

HuddleChat is a distributable Rails engine gem installed from git tags:

```ruby
gem "huddle_chat", github: "blairanderson/huddle_chat", tag: "vX.Y.Z"
```

A release = one commit (`Release vX.Y.Z`) touching exactly these files, plus a
matching `vX.Y.Z` tag, pushed with tags:

- `lib/huddle_chat/version.rb` (gemspec reads version from here; Gemfile.lock is untracked)
- `CHANGELOG.md`
- `README.md` (pinned install tag)

## Steps

### 1. Preflight — stop and alert the user if any of these fail

1. **Clean tree**: `git status --porcelain` must be empty.
2. **On main**: `git branch --show-current` must be `main`.
3. **Something to release**: find the last tag (`git describe --tags --abbrev=0`)
   and confirm `git log --oneline <last-tag>..HEAD` is non-empty AND
   `CHANGELOG.md` has a non-empty `[Unreleased]` section. If commits exist but
   `[Unreleased]` is empty, stop — every change must have a CHANGELOG entry
   (see CLAUDE.md); write the missing entries first, in a separate commit.
4. **Frontend bundle is fresh**: if `git diff --stat <last-tag>..HEAD -- frontend/src/`
   shows changes but `app/assets/builds/huddle_chat/` has none, the bundle was
   never rebuilt. Rebuild (`cd frontend && npm run build`), commit the bundle
   as its own commit, then continue.
5. **Upgrade instructions present**: if `git diff --stat <last-tag>..HEAD -- db/migrate/`
   shows new migrations, the `[Unreleased]` section must tell operators to run
   `bin/rails huddle_chat:install:migrations db:migrate`. If it doesn't, add it.
6. **Tests pass**: run `bin/rails test`. Any failure stops the release.

### 2. Decide the new version

Current version is in `lib/huddle_chat/version.rb`.

- If the argument is an explicit version (`0.4.0`), use it.
- If the argument is `patch` / `minor` / `major`, apply it.
- Otherwise decide from the commits since the last tag and the `[Unreleased]` entries:
  - **Patch** (x.y.Z): bug fixes, copy tweaks, frontend polish, no operator action required
  - **Minor** (x.Y.0): new features, new config options, new migrations, anything requiring operator action on upgrade
  - **Major** (X.0.0): breaking changes — removed/renamed config, incompatible schema or API changes

### 3. Apply the release edits

1. `lib/huddle_chat/version.rb`: set `VERSION = "X.Y.Z"`.
2. `CHANGELOG.md`: rename `## [Unreleased]` to `## [X.Y.Z] - YYYY-MM-DD`
   (today's date). If any entry requires operator action, make sure it's under
   an explicit "Upgrading from <previous version>" subsection like prior
   releases (see the 0.3.0 entry for the shape).
3. `README.md`: update the pinned install tag to `tag: "vX.Y.Z"`.

### 4. Commit, tag, push

```sh
git commit -am "Release vX.Y.Z"
git tag vX.Y.Z
git push && git push --tags
```

### 5. Confirm

Report: old version → new version, why that increment, and the one-line
upgrade action existing installations must take (or "no action needed").
