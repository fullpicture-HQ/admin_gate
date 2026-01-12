# frozen_string_literal: true

require_relative "boot"

require "rails"
require "action_controller/railtie"

Bundler.require(*Rails.groups)

require "admin_gate"

module Dummy
  class Application < Rails::Application
    config.load_defaults Rails::VERSION::STRING.to_f
    config.eager_load = false
    config.secret_key_base = "test_secret_key_base_for_dummy_app"

    # Disable credentials file requirement for testing
    config.credentials.content_path = Rails.root.join("config/credentials/test.yml.enc")
    config.credentials.key_path = Rails.root.join("config/credentials/test.key")
  end
end
