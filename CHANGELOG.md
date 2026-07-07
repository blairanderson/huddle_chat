# Changelog

All notable changes to HuddleChat are documented here.

## [Unreleased]

### Changed

- Deleting a chat from the sidebar now asks for confirmation (native browser
  confirm dialog) before deleting. Frontend-only change shipped in the
  prebuilt bundle — no operator action required; existing and fresh installs
  pick it up on gem upgrade.

## [0.3.0] - 2026-07-07

### Upgrading from 0.2.0

Existing installations must take two actions:

1. **Run the new migration** (adds `annotations` to `huddle_chat_messages`):

   ```sh
   bin/rails huddle_chat:install:migrations db:migrate
   ```

2. **Decide on web search.** It is **on by default** and each search the
   model performs bills ~$0.005 to your OpenRouter key (visible in the usage
   dashboard like any other cost). To turn it off:

   ```ruby
   # config/initializers/huddle_chat.rb
   c.web_search = false
   ```

No other action required: new config options (`web_search_options`, `fusion`,
`fusion_options`, `request_options`) default to off/empty, and the model
catalog now maintains itself — you can delete any scheduled
`huddle_chat:sync_models` cron/recurring entry, though keeping it is harmless.

### Added
- **Self-refreshing model catalog**: the models endpoint now populates itself —
  an empty catalog syncs inline from OpenRouter on first request (no more
  single-model picker on fresh installs), a stale one (> 24h) serves the cache
  and refreshes via `SyncModelsJob` in the background, and sync failures
  degrade to the cached list. Manual/scheduled syncing is no longer required.
- The catalog sync now filters to **text-in/text-out chat models** using
  OpenRouter's `architecture` modality metadata — TTS/audio-output,
  image-generation, and audio-transcription models never reach the picker.
  Vision models (text+image input, text output) remain available.
- **Web search**: OpenRouter's `openrouter:web_search` server tool is attached
  by default (`HuddleChat.web_search`), so models can search the live web when
  it helps. Users get a 🌐 composer toggle per conversation; source citations
  (`url_citation` annotations) are persisted on the message and rendered as
  links under the reply. Tune via `HuddleChat.web_search_options`.
- **Fusion**: opt-in `openrouter:fusion` server tool (`HuddleChat.fusion` +
  `fusion_options`) — a panel of models answers in parallel, a judge compares,
  and the chat model synthesizes the final answer.
- **Full OpenRouter API passthrough**: `HuddleChat.request_options` is merged
  verbatim into every chat request body (reasoning effort, provider routing,
  transforms, plugins, …). Core keys (`model`, `messages`, `stream`) always win.
- Migration: `annotations` text column on `huddle_chat_messages` (JSON-serialized
  array of OpenRouter annotations). Run `bin/rails huddle_chat:install:migrations db:migrate`
  when upgrading.

### Fixed
- `HuddleChat::OpenRouter::Error` moved to its own file so Zeitwerk can autoload
  it regardless of load order (previously referencing it before
  `OpenRouter::Client` raised `NameError`).
- Configurable **starter prompts**: `HuddleChat.default_prompts` (an array of
  strings) renders clickable suggestions on the empty / new-chat view. Clicking
  one opens a new conversation with the composer pre-filled. Surfaced through the
  SPA bootstrap payload; empty by default.

## [0.2.0] - 2026-07-06

### Changed — Rails 6.1 compatibility
- Lowered the minimum supported Rails to **6.1** (`spec.add_dependency "rails",
  ">= 6.1", "< 9"`). The engine now mounts on hosts running Rails 6.1 through
  8.x.
- Engine migrations declare `ActiveRecord::Migration[6.1]` so they run on the
  oldest supported host.
- Gave the composite `[resource_type, resource_id]` indexes on
  `huddle_chat_conversations` and `huddle_chat_messages` explicit short names
  (`idx_hc_conversations_on_resource`, `idx_hc_messages_on_resource`) to stay
  within Postgres's 63-character identifier limit on older Rails.

### Fixed (host-compatibility hardening)
- `HuddleChat.user_class` now resolves a configured class name with
  `safe_constantize`, so a host with **no user model** (or a not-yet-loaded /
  misspelled name) degrades to `nil` instead of raising `uninitialized
  constant`. `owner_name` degrades to `nil` in that mode.
- `ConversationChannel` resolves its superclass at load time, so hosts **without
  ActionCable** (`--api` / `--skip-action-cable`) eager-load in production.
- `OpenRouter::Client` raises a typed `HuddleChat::OpenRouter::Error` on any
  non-2xx response (bad key, rate limit, outage); `AssistantReply` catches it
  and persists `Message#error` instead of a silent empty reply.
- Ownership stamping works whether the host's current user is an ActiveRecord
  record, a plain object with an integer id, or absent.

### Added — host compatibility matrix
- A second test host `test/dummy_minimal` (no user model, no ActionCable) and a
  `HostBootMatrixTest` that subprocess-boots every host in production
  eager-load. Guards "mountable on any Rails app" on every test run.

### Added
- Mountable Rails engine scaffold with `isolate_namespace HuddleChat`.
- Blazer-style host integration: `HuddleChat.configure`, nil-safe `user_class` /
  `user_method` resolution, `parent_controller`, `before_action_method`,
  `authorize_admin`, and an optional polymorphic workspace `resource_method`.
- Data model: `Conversation`, `Message`, and `Model` (OpenRouter catalog cache)
  with a shared two-part `Ownable` concern (`user` + polymorphic `resource`),
  publication scopes, and `readable_by?` authorization.
- `HuddleChat::OpenRouter::Client` (streaming + non-streaming completions,
  model list) and the transport-agnostic `HuddleChat::AssistantReply` producer
  that owns persistence, usage capture, autotitling, and cancellation.
- Three streaming transports sharing one producer: SSE (default), ActionCable
  (`GetNextAiMessageJob` + `ConversationChannel`), and a synchronous JSON
  fallback.
- Jobs: `SyncModelsJob`, `AutotitleConversationJob`, `GetNextAiMessageJob`.
- JSON API under `/api/v1`: conversations CRUD, messages (streaming),
  publications, models, and an admin-gated usage rollup.
- React + Vite + TypeScript SPA (chat with streaming, sidebar, team library,
  model picker, publish toggle, admin usage dashboard) built into
  `app/assets/builds/huddle_chat/`.
- Install generator, `huddle_chat:sync_models` / `huddle_chat:build_frontend`
  rake tasks, and host-facing documentation.
