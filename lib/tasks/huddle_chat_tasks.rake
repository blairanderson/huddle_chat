namespace :huddle_chat do
  desc "Seed / refresh the OpenRouter model catalog"
  task sync_models: :environment do
    HuddleChat::SyncModelsJob.perform_now
    puts "HuddleChat: synced #{HuddleChat::Model.count} models."
  end

  desc "Build the React SPA into app/assets/builds/huddle_chat (engine development)"
  task :build_frontend do
    engine_root = File.expand_path("../..", __dir__)
    frontend    = File.join(engine_root, "frontend")

    unless File.directory?(frontend)
      warn "HuddleChat: no frontend/ directory found (this task is for engine development)."
      next
    end

    Dir.chdir(frontend) do
      sh "npm install"
      sh "npm run build"
    end
    puts "HuddleChat: built app/assets/builds/huddle_chat/huddle_chat.js"
  end
end
