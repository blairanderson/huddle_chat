import { boot } from "./api";
import type { Message } from "./types";

export interface StreamHandlers {
  onDelta: (text: string) => void;
  onDone: (message: Message | null, title: string | null) => void;
  onError: (err: unknown) => void;
}

// Picks a transport from the bootstrap capabilities. Tries SSE first (POST +
// ReadableStream), and transparently falls back to a plain JSON request if the
// live connection fails mid-flight. Stop via the returned controller.
export interface SendOptions {
  // Per-message override for the web search server tool; omit to use the
  // server-configured default.
  webSearch?: boolean;
}

export function sendMessage(
  conversationId: number,
  content: string,
  model: string,
  handlers: StreamHandlers,
  options: SendOptions = {},
) {
  const controller = new AbortController();
  const url = `${boot.api_base}/conversations/${conversationId}/messages`;
  const payload = JSON.stringify({
    message: { content },
    model,
    ...(options.webSearch !== undefined ? { web_search: options.webSearch } : {}),
  });

  const base = (accept: string): RequestInit => ({
    method: "POST",
    headers: { "X-CSRF-Token": boot.csrf_token, "Content-Type": "application/json", Accept: accept },
    credentials: "same-origin",
    body: payload,
    signal: controller.signal,
  });

  const runSSE = async () => {
    const res = await fetch(url, base("text/event-stream"));
    if (!res.ok || !res.body) throw new Error(`SSE ${res.status}`);
    const reader = res.body.getReader();
    const decoder = new TextDecoder();
    let buffer = "";
    for (;;) {
      const { done, value } = await reader.read();
      if (done) break;
      buffer += decoder.decode(value, { stream: true });
      let idx: number;
      while ((idx = buffer.indexOf("\n\n")) !== -1) {
        const event = buffer.slice(0, idx);
        buffer = buffer.slice(idx + 2);
        for (const line of event.split("\n")) {
          const trimmed = line.trim();
          if (!trimmed.startsWith("data:")) continue;
          const data = trimmed.slice(5).trim();
          if (!data) continue;
          const json = JSON.parse(data);
          if (json.delta) handlers.onDelta(json.delta as string);
          if (json.done) handlers.onDone(json.message ?? null, json.title ?? null);
        }
      }
    }
  };

  const runJSON = async () => {
    const res = await fetch(url, base("application/json"));
    if (!res.ok) throw new Error(`JSON ${res.status}`);
    const data = await res.json();
    if (data.message?.content) handlers.onDelta(data.message.content as string);
    handlers.onDone(data.message ?? null, data.title ?? null);
  };

  (async () => {
    try {
      if (boot.streaming.transports.includes("sse")) {
        try {
          await runSSE();
          return;
        } catch (err) {
          if (controller.signal.aborted) throw err; // user pressed Stop
          // otherwise fall through to the always-available JSON transport
        }
      }
      await runJSON();
    } catch (err) {
      handlers.onError(err);
    }
  })();

  return { stop: () => controller.abort() };
}
