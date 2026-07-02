module HuddleChat
  class Engine < ::Rails::Engine
    isolate_namespace HuddleChat

    # Serve the prebuilt React bundle under both Propshaft and Sprockets.
    initializer "huddle_chat.assets" do |app|
      builds = root.join("app/assets/builds")
      if app.config.respond_to?(:assets)
        app.config.assets.paths << builds.to_s
        app.config.assets.precompile += %w[huddle_chat/huddle_chat.js]
      end
    end
  end
end
