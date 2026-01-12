# frozen_string_literal: true

require_relative "lib/admin_gate/version"

Gem::Specification.new do |spec|
  spec.name = "admin_gate"
  spec.version = AdminGate::VERSION
  spec.authors = ["Nicolas Filzi"]
  spec.email = ["nicolas.filzi@gmail.com"]

  spec.summary = "HTTP Basic Auth for mounted Rails engines"
  spec.description = "Protect Sidekiq, PgHero, MissionControl and other mounted engines with HTTP Basic Auth using a simple DSL"
  spec.homepage = "https://github.com/nfilzi/admin_gate"
  spec.license = "MIT"
  spec.required_ruby_version = ">= 3.0"

  spec.metadata["homepage_uri"] = spec.homepage
  spec.metadata["source_code_uri"] = spec.homepage
  spec.metadata["changelog_uri"] = "#{spec.homepage}/blob/main/CHANGELOG.md"

  spec.files = Dir.chdir(__dir__) do
    Dir["{lib}/**/*", "LICENSE.txt", "README.md", "CHANGELOG.md"]
  end
  spec.require_paths = ["lib"]

  spec.add_dependency "rack", ">= 2.0"
  spec.add_dependency "railties", ">= 6.0"
end
