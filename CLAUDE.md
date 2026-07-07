# CLAUDE.md — HuddleChat engine

HuddleChat is a **distributable Rails engine gem**, not an app. Every change
ships to existing host applications that install it via Gemfile and upgrade by
bumping a version/tag. Treat every diff as something a stranger must adopt.

## Rule: every change ships with upgrade + installation details

Any change — code, schema, config, frontend — MUST include what an **existing
installation** has to do to adopt it, and what a **fresh install** gets. This
is not optional polish; do it in the same commit as the change.

Concretely:

1. **CHANGELOG.md** (`[Unreleased]` section): describe the change AND the
   operator action it requires. No action needed? Say nothing extra. Action
   needed? Spell out the exact command or initializer line.
2. **New migrations**: existing users must be told to run
   `bin/rails huddle_chat:install:migrations db:migrate`. Add that to the
   CHANGELOG entry. Migrations declare `ActiveRecord::Migration[6.1]` and must
   work on SQLite, MySQL, and Postgres (no adapter-specific column types
   without an adapter-aware fallback).
3. **New config options**: update all three places —
   `lib/huddle_chat/configuration.rb` (defaults + comments),
   `lib/generators/huddle_chat/install/templates/huddle_chat.rb` (the
   initializer new users copy), and the README configuration block.
4. **Behavior changes that are on by default** (especially anything that
   spends money on the host's OpenRouter key): call this out prominently in
   the CHANGELOG with the one-line opt-out.
5. **Frontend changes** (`frontend/src/`): rebuild and commit the bundle
   (`cd frontend && npm run build` → `app/assets/builds/huddle_chat/`).
   Hosts consume the prebuilt asset; source changes alone ship nothing.
6. **Releases**: move `[Unreleased]` under a version heading, bump
   `lib/huddle_chat/version.rb`, tag, and update the README's pinned install
   tag.

## Repo facts

- Host compatibility: Rails 6.1 through 8.x — guard any API that changed
  across those versions (e.g. `serialize` coder syntax).
- Tests: `bin/rails test` (runs against the SQLite dummy app in `test/dummy`;
  all OpenRouter HTTP is WebMock-stubbed).
- Frontend: React SPA in `frontend/`, built with Vite into a single IIFE
  bundle; `npm run build` also typechecks.
- All OpenRouter traffic goes through `HuddleChat::OpenRouter::Client`; all
  reply persistence through `HuddleChat::AssistantReply`. Keep it that way.
