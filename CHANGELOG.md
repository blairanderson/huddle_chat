# Changelog

All notable changes to HuddleChat are documented here.

## [Unreleased]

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
