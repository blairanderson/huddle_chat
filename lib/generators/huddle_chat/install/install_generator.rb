require "rails/generators"

module HuddleChat
  module Generators
    # Copies the initializer template into the host app and prints the
    # remaining wiring steps (migrations, mount, credentials, model seed).
    class InstallGenerator < Rails::Generators::Base
      source_root File.expand_path("templates", __dir__)

      def copy_initializer
        template "huddle_chat.rb", "config/initializers/huddle_chat.rb"
      end

      def print_next_steps
        say ""
        say "HuddleChat installed. Next steps:", :green
        say "  1. Mount the engine in config/routes.rb:"
        say "       mount HuddleChat::Engine, at: \"/chat\""
        say "  2. Add your OpenRouter key to encrypted credentials:"
        say "       openrouter:\n         api_key: sk-or-..."
        say "  3. Copy + run the engine migrations:"
        say "       bin/rails huddle_chat:install:migrations"
        say "       bin/rails db:migrate"
        say "  4. Seed the model catalog:"
        say "       bin/rails huddle_chat:sync_models"
        say "  5. Review config/initializers/huddle_chat.rb (auth + workspace scope)."
        say ""
      end
    end
  end
end
