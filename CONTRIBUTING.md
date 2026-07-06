# Contributing to HuddleChat

Thanks for helping build HuddleChat. This is a mountable Rails engine with a
React SPA, so a change usually touches Ruby, tests, and sometimes the frontend
bundle. This guide covers the workflow that keeps all three green.

## Getting set up

```bash
git clone https://github.com/blairanderson/huddle_chat
cd huddle_chat
bundle install
bin/rails db:migrate       # prepares test/dummy
bin/rails test             # should be all green
```

Requirements: the engine supports **Rails 6.1–8.x** on the host. Local
development uses Ruby 3.4+ and the latest Rails; Node 18+ is only needed if you
touch the frontend (`frontend/`).

## Running the app locally

```bash
cd test/dummy && bin/rails server   # mounts the engine at /huddle_chat
```

The dummy host provides `User` + `Team` and header-based auth for testing
(`X-User-Id`, `X-Team-Id`).

## Tests are required

Every change ships with tests. The suite lives in `test/` and runs on the
`test/dummy` host.

```bash
bin/rails test                                   # everything
bin/rails test test/models/huddle_chat/          # a directory
bin/rails test test/services/.../client_test.rb  # one file
```

- **Models / services / jobs** → unit tests. OpenRouter HTTP is stubbed with
  WebMock — never hit the network in a test.
- **Controllers** → integration tests against the mounted engine.
- **Host compatibility** → `test/hosts/boot_matrix_test.rb` boots the engine
  inside every host in `test/` (full stack + `dummy_minimal`) in production
  eager-load. If you add a load-time dependency, add or update a host so the
  matrix proves the engine still boots on a leaner app.

## Host-decoupling rules (important)

The engine must run on **any** Rails app, so:

- Never hard-depend on a host `User` model. Resolve it through
  `HuddleChat.user_class` (nil-safe) and guard access, as `Ownable#owner_name`
  does.
- Never assume a framework is present. ActionCable is optional
  (`ConversationChannel` resolves its superclass at load time). If you add a
  framework touchpoint, gate it and cover it in the boot matrix.
- Read config through `HuddleChat.*` accessors, not `ENV`. Credentials come
  from the host.

If a change could break a lean host, add a host variant under `test/` and a
matrix entry before merging.

## Style & checks

```bash
bundle exec rubocop            # rubocop-rails-omakase; must be clean
bin/rails zeitwerk:check       # run inside test/dummy in production env
```

Conventions this codebase follows:

- Datetime-over-boolean columns with `<event>_at` / `<event>_by` (e.g.
  `published_at`, `cancelled_by`).
- Thin, noun-shaped controllers; persistence/streaming logic lives in
  `app/services/huddle_chat/`.
- All three streaming transports share `AssistantReply` — keep that the single
  place that talks to OpenRouter and persists messages.

## Frontend changes

The React source is in `frontend/` (Vite + React + TypeScript) and builds a
single self-contained bundle into `app/assets/builds/huddle_chat/`.

```bash
cd frontend && npm install
npm run dev                          # dev server, proxies /chat/api to :3000
bin/rails huddle_chat:build_frontend # rebuild the committed bundle
```

**Commit the rebuilt `app/assets/builds/huddle_chat/huddle_chat.js`** with any
frontend change — hosts install prebuilt assets and never run Node.

## Submitting a change

1. Branch from `main`.
2. Make the change with tests; keep `bin/rails test`, `rubocop`, and
   `zeitwerk:check` green.
3. If you touched the frontend, rebuild and commit the bundle.
4. Update `CHANGELOG.md` under `## [Unreleased]`.
5. Open a PR describing the change and the host configurations it affects.

## Reporting bugs

Open an issue with the Rails version, the host configuration (does it have a
`User` model? ActionCable? a workspace scope?), and a reproduction. Host details
matter more here than in a typical app because the engine adapts to them.
