import type { Bootstrap, Conversation, Model, Usage } from "./types";

export const boot: Bootstrap = (window as unknown as { HUDDLE_CHAT: Bootstrap }).HUDDLE_CHAT;

function headers(json = false): Record<string, string> {
  const h: Record<string, string> = { "X-CSRF-Token": boot.csrf_token };
  if (json) h["Content-Type"] = "application/json";
  return h;
}

async function request<T>(method: string, path: string, body?: unknown): Promise<T> {
  const res = await fetch(boot.api_base + path, {
    method,
    headers: headers(Boolean(body)),
    credentials: "same-origin",
    body: body ? JSON.stringify(body) : undefined,
  });
  if (!res.ok) throw new Error(`${method} ${path} → ${res.status}`);
  if (res.status === 204) return null as T;
  return (await res.json()) as T;
}

export const api = {
  conversations: (scope: "mine" | "team") =>
    request<Conversation[]>("GET", `/conversations?scope=${scope}`),
  conversation: (id: number) => request<Conversation>("GET", `/conversations/${id}`),
  createConversation: (title?: string) =>
    request<Conversation>("POST", "/conversations", { conversation: { title } }),
  deleteConversation: (id: number) => request<null>("DELETE", `/conversations/${id}`),
  publish: (id: number) => request<Conversation>("POST", `/conversations/${id}/publication`),
  unpublish: (id: number) => request<Conversation>("DELETE", `/conversations/${id}/publication`),
  models: () => request<Model[]>("GET", "/models"),
  usage: () => request<Usage>("GET", "/usage"),
};
