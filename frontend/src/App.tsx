import { useCallback, useEffect, useRef, useState } from "react";
import Markdown from "react-markdown";
import remarkGfm from "remark-gfm";
import { api, boot } from "./api";
import { sendMessage } from "./useAssistantStream";
import type { Conversation, Message, Model } from "./types";

type Scope = "mine" | "team";
type View = "chat" | "usage";

export default function App() {
  const [scope, setScope] = useState<Scope>("mine");
  const [view, setView] = useState<View>("chat");
  const [list, setList] = useState<Conversation[]>([]);
  const [current, setCurrent] = useState<Conversation | null>(null);
  const [models, setModels] = useState<Model[]>([]);
  const [model, setModel] = useState<string>(boot.default_model);
  const [prefill, setPrefill] = useState("");

  const loadList = useCallback(async () => {
    setList(await api.conversations(scope));
  }, [scope]);

  useEffect(() => { loadList(); }, [loadList]);
  useEffect(() => { api.models().then(setModels).catch(() => setModels([])); }, []);

  const open = async (id: number) => {
    setView("chat");
    setCurrent(await api.conversation(id));
  };

  const newChat = async (initial = "") => {
    const convo = await api.createConversation();
    setScope("mine");
    setPrefill(initial);
    setCurrent({ ...convo, messages: [] });
    loadList();
  };

  const remove = async (id: number) => {
    if (!window.confirm("Delete this chat? This cannot be undone.")) return;
    await api.deleteConversation(id);
    if (current?.id === id) setCurrent(null);
    loadList();
  };

  return (
    <div className="hc-app">
      <aside className="hc-sidebar">
        <header>
          <h1>{document.title || "HuddleChat"}</h1>
          <div className="hc-tabs">
            <button className={scope === "mine" ? "active" : ""} onClick={() => setScope("mine")}>
              My chats
            </button>
            <button className={scope === "team" ? "active" : ""} onClick={() => setScope("team")}>
              Team library
            </button>
          </div>
        </header>
        {scope === "mine" && (
          <button className="hc-btn hc-new" onClick={() => newChat()}>+ New chat</button>
        )}
        <div className="hc-list">
          {list.map((c) => (
            <div
              key={c.id}
              className={`hc-list-item ${current?.id === c.id ? "active" : ""}`}
              onClick={() => open(c.id)}
            >
              <span className="title">{c.title || "Untitled"}</span>
              <span className="meta">
                {scope === "team" ? `by ${c.owner_name ?? "—"}` : c.published ? "Published" : "Private"}
                {scope === "mine" && (
                  <button
                    className="hc-link"
                    style={{ float: "right" }}
                    onClick={(e) => { e.stopPropagation(); remove(c.id); }}
                  >
                    Delete
                  </button>
                )}
              </span>
            </div>
          ))}
          {list.length === 0 && <div className="hc-list-item meta">Nothing here yet</div>}
        </div>
        {boot.is_admin && (
          <div style={{ padding: 12, borderTop: "1px solid var(--border)" }}>
            <button className="hc-link" onClick={() => setView(view === "usage" ? "chat" : "usage")}>
              {view === "usage" ? "← Back to chat" : "Usage dashboard"}
            </button>
          </div>
        )}
      </aside>

      <main className="hc-main">
        {view === "usage" ? (
          <UsageDashboard />
        ) : current ? (
          <ChatView
            key={current.id}
            conversation={current}
            initialInput={prefill}
            models={models}
            model={model}
            setModel={setModel}
            onChanged={loadList}
            readOnly={scope === "team" && !current.mine}
          />
        ) : (
          <div className="hc-empty hc-welcome">
            <p className="hc-welcome-title">Start a new conversation</p>
            {boot.default_prompts.length > 0 && (
              <div className="hc-prompts">
                {boot.default_prompts.map((p, i) => (
                  <button key={i} className="hc-prompt" onClick={() => newChat(p)}>
                    {p}
                  </button>
                ))}
              </div>
            )}
            <button className="hc-btn hc-new" onClick={() => newChat()}>+ New chat</button>
          </div>
        )}
      </main>
    </div>
  );
}

function ChatView({
  conversation,
  initialInput = "",
  models,
  model,
  setModel,
  onChanged,
  readOnly,
}: {
  conversation: Conversation;
  initialInput?: string;
  models: Model[];
  model: string;
  setModel: (m: string) => void;
  onChanged: () => void;
  readOnly: boolean;
}) {
  const [messages, setMessages] = useState<Message[]>(conversation.messages ?? []);
  const [streaming, setStreaming] = useState<string | null>(null);
  const [busy, setBusy] = useState(false);
  const [published, setPublished] = useState(conversation.published);
  const [input, setInput] = useState(initialInput);
  const [webSearch, setWebSearch] = useState(boot.web_search);
  const stopRef = useRef<{ stop: () => void } | null>(null);
  const threadRef = useRef<HTMLDivElement>(null);

  useEffect(() => {
    threadRef.current?.scrollTo(0, threadRef.current.scrollHeight);
  }, [messages, streaming]);

  const submit = () => {
    const content = input.trim();
    if (!content || busy) return;
    setInput("");
    setMessages((m) => [...m, userMessage(content)]);
    setStreaming("");
    setBusy(true);

    let acc = "";
    stopRef.current = sendMessage(conversation.id, content, model, {
      onDelta: (t) => { acc += t; setStreaming(acc); },
      onDone: (msg) => {
        setStreaming(null);
        setBusy(false);
        setMessages((m) => [...m, msg ?? assistantMessage(acc)]);
        onChanged();
      },
      onError: () => {
        setStreaming(null);
        setBusy(false);
        setMessages((m) => [...m, assistantMessage(acc || "⚠️ Something went wrong.")]);
      },
    }, boot.web_search ? { webSearch } : {});
  };

  const togglePublish = async () => {
    const updated = published ? await api.unpublish(conversation.id) : await api.publish(conversation.id);
    setPublished(updated.published);
    onChanged();
  };

  return (
    <>
      <div className="hc-toolbar">
        {!readOnly && (
          <select value={model} onChange={(e) => setModel(e.target.value)}>
            {models.length === 0 && <option value={model}>{model}</option>}
            {models.map((m) => (
              <option key={m.slug} value={m.slug}>{m.name || m.slug}</option>
            ))}
          </select>
        )}
        <div className="hc-spacer" />
        {conversation.mine && (
          <button className="hc-btn" onClick={togglePublish}>
            {published ? "Unpublish" : "Publish to team"}
          </button>
        )}
      </div>

      <div className="hc-thread" ref={threadRef}>
        {messages.map((m) => (
          <MessageBubble key={m.id} message={m} />
        ))}
        {streaming !== null && (
          <div className="hc-msg assistant">
            <div className="role">assistant</div>
            <div className="body">
              {streaming ? <Markdown remarkPlugins={[remarkGfm]}>{streaming}</Markdown> : <span className="hc-typing">Thinking…</span>}
            </div>
          </div>
        )}
      </div>

      {!readOnly && (
        <div className="hc-composer">
          {boot.web_search && (
            <button
              className={`hc-toggle ${webSearch ? "active" : ""}`}
              title={webSearch ? "Web search on — the model can search the live web" : "Web search off"}
              onClick={() => setWebSearch((v) => !v)}
            >
              🌐
            </button>
          )}
          <textarea
            value={input}
            placeholder="Message…"
            onChange={(e) => setInput(e.target.value)}
            onKeyDown={(e) => {
              if (e.key === "Enter" && !e.shiftKey) { e.preventDefault(); submit(); }
            }}
          />
          {busy ? (
            <button className="hc-stop" onClick={() => stopRef.current?.stop()}>Stop</button>
          ) : (
            <button className="hc-send" onClick={submit} disabled={!input.trim()}>Send</button>
          )}
        </div>
      )}
    </>
  );
}

function MessageBubble({ message }: { message: Message }) {
  const citations = (message.annotations ?? [])
    .map((a) => a.url_citation)
    .filter((c): c is NonNullable<typeof c> => !!c?.url);

  return (
    <div className={`hc-msg ${message.role}`}>
      <div className="role">{message.role}</div>
      <div className="body">
        <Markdown remarkPlugins={[remarkGfm]}>{message.content || ""}</Markdown>
      </div>
      {citations.length > 0 && (
        <div className="hc-sources">
          <span className="hc-sources-label">Sources:</span>
          {citations.map((c, i) => (
            <a key={i} href={c.url} target="_blank" rel="noopener noreferrer">
              {c.title || hostname(c.url)}
            </a>
          ))}
        </div>
      )}
      {message.completion_tokens != null && message.completion_tokens > 0 && (
        <div className="hc-usagetag">
          {message.model_slug} · {(message.prompt_tokens ?? 0) + (message.completion_tokens ?? 0)} tokens
          {message.cost_micros ? ` · $${(message.cost_micros / 1_000_000).toFixed(4)}` : ""}
        </div>
      )}
    </div>
  );
}

function UsageDashboard() {
  const [usage, setUsage] = useState<Awaited<ReturnType<typeof api.usage>> | null>(null);
  useEffect(() => { api.usage().then(setUsage).catch(() => setUsage(null)); }, []);
  if (!usage) return <div className="hc-empty">Loading usage…</div>;
  const dollars = (micros: number) => `$${(micros / 1_000_000).toFixed(4)}`;

  return (
    <div className="hc-usage">
      <h2>Usage</h2>
      <h3>By user</h3>
      <table>
        <thead><tr><th>User</th><th>Messages</th><th>Prompt</th><th>Completion</th><th>Cost</th></tr></thead>
        <tbody>
          {usage.by_user.map((r) => (
            <tr key={String(r.user_id)}>
              <td>{r.user_name ?? r.user_id}</td>
              <td>{r.count}</td><td>{r.prompt_tokens}</td><td>{r.completion_tokens}</td><td>{dollars(r.cost_micros)}</td>
            </tr>
          ))}
        </tbody>
      </table>
      <h3>By model</h3>
      <table>
        <thead><tr><th>Model</th><th>Messages</th><th>Prompt</th><th>Completion</th><th>Cost</th></tr></thead>
        <tbody>
          {usage.by_model.map((r) => (
            <tr key={r.model_slug}>
              <td>{r.model_slug}</td>
              <td>{r.count}</td><td>{r.prompt_tokens}</td><td>{r.completion_tokens}</td><td>{dollars(r.cost_micros)}</td>
            </tr>
          ))}
        </tbody>
      </table>
    </div>
  );
}

function hostname(url: string): string {
  try { return new URL(url).hostname; } catch { return url; }
}

let tempId = -1;
const userMessage = (content: string): Message => stub("user", content);
const assistantMessage = (content: string): Message => stub("assistant", content);
function stub(role: Message["role"], content: string): Message {
  return {
    id: tempId--, role, content, model_slug: null, prompt_tokens: null,
    completion_tokens: null, cost_micros: null, annotations: null, completed_at: null,
    cancelled_at: null, error: null, created_at: new Date().toISOString(),
  };
}
