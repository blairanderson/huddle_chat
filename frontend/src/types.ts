export interface Bootstrap {
  mount_path: string;
  api_base: string;
  csrf_token: string;
  default_model: string;
  default_prompts: string[];
  web_search: boolean;
  streaming: { transports: string[]; default: string };
  user: { identifier: number | string; name: string; email?: string } | null;
  is_admin: boolean;
}

export interface Conversation {
  id: number;
  title: string | null;
  published: boolean;
  published_at: string | null;
  published_by: string | null;
  last_message_at: string | null;
  owner_name: string | null;
  mine: boolean;
  created_at: string;
  messages?: Message[];
}

// Raw OpenRouter annotation, e.g. a url_citation from the web search tool.
export interface Annotation {
  type: string;
  url_citation?: { url: string; title?: string | null; content?: string | null };
}

export interface Message {
  id: number;
  role: "user" | "assistant" | "system";
  content: string;
  model_slug: string | null;
  prompt_tokens: number | null;
  completion_tokens: number | null;
  cost_micros: number | null;
  annotations: Annotation[] | null;
  completed_at: string | null;
  cancelled_at: string | null;
  error: string | null;
  created_at: string;
}

export interface Model {
  slug: string;
  name: string | null;
  context_length: number | null;
}

export interface Usage {
  totals: UsageRow;
  by_user: (UsageRow & { user_id: number; user_name: string | null })[];
  by_model: (UsageRow & { model_slug: string })[];
}

export interface UsageRow {
  prompt_tokens: number;
  completion_tokens: number;
  cost_micros: number;
  count: number;
}
