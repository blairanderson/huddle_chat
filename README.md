# HuddleChat

An open-source, self-hostable **ChatGPT-style team chat**, packaged as a
mountable Rails engine. Drop it into any Rails app, point it at
[OpenRouter](https://openrouter.ai), and get a full team chat product: private
conversations, a publishable team library, token streaming, and per-user usage
analytics.

- **One LLM backend:** OpenRouter's OpenAI-compatible endpoint fronts every model.
- **Host-owned auth:** the engine ships no `User` table — it defers to your
  app's `current_user` (Blazer pattern).
- **React SPA + JSON API**, with token streaming over SSE (with cable and plain
  JSON fallbacks).
- **Rails 6.1 through 8.x**, Propshaft or Sprockets, no Node required on the host.

## Installation

```ruby
# Gemfile
gem "huddle_chat", github: "blairanderson/huddle_chat", tag: "v0.3.0"
```

```bash
bundle install
bin/rails generate huddle_chat:install    # writes config/initializers/huddle_chat.rb
bin/rails huddle_chat:install:migrations   # copies engine migrations
bin/rails db:migrate
bin/rails huddle_chat:sync_models          # seed the OpenRouter model catalog
```

```ruby
# config/routes.rb
mount HuddleChat::Engine, at: "/chat"
```

Add your OpenRouter key to encrypted credentials:

```yaml
# bin/rails credentials:edit
openrouter:
  api_key: sk-or-...
```

## Configuration

Everything lives in `config/initializers/huddle_chat.rb`:

```ruby
HuddleChat.configure do |c|
  c.parent_controller = "ApplicationController" # inherit host auth + current_user
  c.user_method       = :current_user
  c.user_class        = "User"
  c.user_name         = :name
  c.authorize_admin   = ->(u) { u.admin? }      # gates the usage dashboard

  c.resource_method   = :current_team           # optional workspace scope; nil => personal-only

  c.openrouter_api_key = Rails.application.credentials.dig(:openrouter, :api_key)
  c.default_model      = "openai/gpt-4o-mini"
  c.available_models   = nil                     # nil = all; or an allowlist of slugs

  c.web_search         = true                    # models can search the live web
  # c.web_search_options = { engine: "exa", max_results: 5 }
  # c.fusion             = true                  # multi-model deliberation
  # c.request_options    = { reasoning: { effort: "high" } } # any OpenRouter param

  c.streaming          = :auto                   # :auto | :sse | :cable | :off
  c.app_name           = "HuddleChat"
  c.app_url            = "https://your-app.example.com"

  c.default_prompts    = [                        # starter suggestions on a new chat
    "Summarize this document",
    "Draft a reply to this email"
  ]
end
```

### Web search, fusion, and the full OpenRouter API

HuddleChat attaches OpenRouter [server tools](https://openrouter.ai/docs/guides/features/server-tools/web-search)
to every chat request:

- **Web search** (`c.web_search`, on by default) — the model searches the live
  web when it decides that helps, and replies come back with source citations
  rendered under the message. Users get a 🌐 toggle in the composer to turn it
  off per-conversation; set `c.web_search = false` to remove the feature
  entirely. Searches bill ~$0.005 on the shared key and fold into the usage
  dashboard like any other cost. Tune with `c.web_search_options`
  (`engine`, `max_results`, `allowed_domains`, …).
- **Fusion** (`c.fusion`, off by default) — OpenRouter's
  [multi-model deliberation](https://openrouter.ai/docs/guides/features/server-tools/fusion):
  a panel of models answers in parallel, a judge compares, and your model
  synthesizes the final answer. Configure the panel with `c.fusion_options`.
- **Everything else** (`c.request_options`) — merged verbatim into every
  `chat/completions` request body, so any OpenRouter feature works without
  waiting for a wrapper: `reasoning`, `provider` routing, `transforms`,
  `plugins`, and whatever ships next. Core keys (`model`, `messages`,
  `stream`) always win.

### Starter prompts

`default_prompts` is a list of strings shown as clickable suggestions on the
empty / new-chat view. Clicking one opens a new conversation with the composer
pre-filled. Leave it empty (the default) for no suggestions.

### Ownership model

Every conversation and message carries two-part ownership:

- **`user`** — the creator, a nil-safe association resolved from `user_class`.
  The engine works even if no `User` model exists.
- **`resource`** — a polymorphic workspace scope (Team, Organization, Account…)
  returned by `resource_method`. Publishing a conversation shares it with
  everyone in the **same** resource; it is invisible across resource boundaries.
  With `resource_method` unset, the library is personal-only.

## Streaming transports

The client negotiates a transport from a server-advertised capability list and
always has a JSON fallback:

| Tier | Transport | Infra | Notes |
|------|-----------|-------|-------|
| 1 | **SSE** (default) | threaded Puma | zero extra infra; holds a thread + DB connection per active stream |
| 2 | **ActionCable** | cable adapter (Solid Cable / Redis) | opt-in via `?transport=cable`; offloads to a job |
| 3 | **JSON** | none | always available; synchronous, no streaming |

All three share `HuddleChat::AssistantReply`, so persistence, usage capture, and
autotitling behave identically regardless of transport. Force a tier with
`HuddleChat.streaming`.

## Per-user analytics

Each assistant message records `prompt_tokens`, `completion_tokens`, and
`cost_micros` per user. The admin usage dashboard (in `/chat`, admin only) rolls
these up by user and model. HuddleChat also sends OpenRouter a hashed `user`
attribution field so OpenRouter's own dashboard segments by user — without
leaking your raw user ids.

## The model catalog

The model picker lists OpenRouter's full catalog (hundreds of models), cached
in the `huddle_chat_models` table and kept fresh automatically. Only
**text-in/text-out chat models** are cached — TTS, image-generation, and
transcription models are filtered out at sync time (vision models that accept
text prompts and reply in text are kept):

- **Empty catalog** (fresh install) — the first `GET /models` request syncs
  inline from OpenRouter, so the picker is populated with zero setup.
- **Stale catalog** (older than 24 hours) — requests serve the cached list and
  enqueue `HuddleChat::SyncModelsJob` to refresh in the background.
- **Sync failure** — degrades to whatever is cached; the picker falls back to
  `default_model`.

Restrict what users can pick with `c.available_models = [...]` (an allowlist
of slugs). You can still force a refresh manually with
`bin/rails huddle_chat:sync_models` or schedule one, but neither is required.

## Development

```bash
bin/rails test                       # engine test suite (uses test/dummy)
bin/rails huddle_chat:build_frontend # rebuild the React bundle (needs Node)
cd test/dummy && bin/rails server    # boot the dummy host at /huddle_chat
```

### Host compatibility matrix

The engine is designed to mount on **any** Rails app, so the suite boots it
inside more than one host:

- `test/dummy` — full stack: a `User` model, a `Team` workspace scope, and
  ActionCable.
- `test/dummy_minimal` — **no user model, no ActionCable**, personal-only.

`test/hosts/boot_matrix_test.rb` subprocess-boots each host in production
eager-load mode, so a load-time regression (a missing framework, an
unresolvable `user_class`) fails the build instead of only breaking a stranger's
app. Add a host directory + a matrix entry to cover a new configuration.

The React source lives in `frontend/` (Vite + React + TypeScript) and builds a
single self-contained bundle into `app/assets/builds/huddle_chat/`. **Commit the
built bundle** before `gem build` so hosts need no Node.

## License

MIT.
