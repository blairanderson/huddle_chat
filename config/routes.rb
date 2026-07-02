HuddleChat::Engine.routes.draw do
  namespace :api do
    namespace :v1 do
      resource  :session, only: %i[show]

      resources :conversations, only: %i[index show create update destroy] do
        resources :messages,    only: %i[create]
        resource  :publication, only: %i[create destroy]
      end

      resources :models, only: %i[index]
      resource  :usage,  only: %i[show]
    end
  end

  # SPA shell + client-side routing catch-all (never swallows the JSON API).
  root to: "app#show"
  get "*path", to: "app#show", constraints: ->(req) { !req.path.include?("/api/") }
end
