require_relative "lib/huddle_chat/version"

Gem::Specification.new do |spec|
  spec.name        = "huddle_chat"
  spec.version     = HuddleChat::VERSION
  spec.authors     = [ "Blair Anderson" ]
  spec.email       = [ "blair81@gmail.com" ]
  spec.homepage    = "https://github.com/blairanderson/huddle_chat"
  spec.summary     = "Self-hostable ChatGPT-style team chat as a mountable Rails engine (OpenRouter)."
  spec.description = "HuddleChat is an open-source, self-hostable team chat product packaged as a " \
                     "mountable Rails engine. It defers auth to the host app (Blazer pattern), streams " \
                     "tokens from OpenRouter over SSE/cable/JSON, and captures per-user usage analytics."
  spec.license     = "MIT"

  spec.metadata["source_code_uri"] = spec.homepage
  spec.metadata["changelog_uri"]   = "#{spec.homepage}/blob/main/CHANGELOG.md"

  spec.files = Dir.chdir(File.expand_path(__dir__)) do
    Dir["{app,config,db,lib}/**/*", "MIT-LICENSE", "Rakefile", "README.md"]
  end

  spec.add_dependency "rails", ">= 7.1", "< 9"
  spec.add_dependency "faraday", "~> 2.0"
end
