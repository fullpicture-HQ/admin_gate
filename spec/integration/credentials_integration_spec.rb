# frozen_string_literal: true

require "spec_helper"

ENV["RAILS_ENV"] = "test"
require "rails"
require "action_controller/railtie"
require "admin_gate"
AdminGate.load_railtie!
require File.expand_path("../dummy/config/environment", __dir__)

RSpec.describe "Credentials Integration" do
  before do
    AdminGate.reset!
  end

  describe "Rails credentials resolution" do
    # Note: This test requires the dummy app to have credentials set up
    # For CI, we rely on env vars or explicit config

    context "with custom credentials path" do
      before do
        AdminGate.configure do |config|
          config.credentials_path = [:custom, :auth]
        end
      end

      it "attempts to read from custom path" do
        # Will return nil since credentials don't exist at this path
        creds = AdminGate.configuration.resolve_credentials

        expect(creds[:user]).to be_nil
        expect(creds[:password]).to be_nil
      end
    end

    context "with nested credentials path" do
      before do
        AdminGate.configure do |config|
          config.credentials_path = [:services, :admin_dashboard, :auth]
        end
      end

      it "handles deeply nested paths" do
        creds = AdminGate.configuration.resolve_credentials

        # Returns nil gracefully when path doesn't exist
        expect(creds[:user]).to be_nil
      end
    end
  end

  describe "credential priority in Rails context" do
    before do
      ENV["ADMIN_GATE_USER"] = "env_user"
      ENV["ADMIN_GATE_PASSWORD"] = "env_pass"
    end

    it "env vars work as fallback" do
      creds = AdminGate.configuration.resolve_credentials

      expect(creds[:user]).to eq("env_user")
      expect(creds[:password]).to eq("env_pass")
    end

    it "explicit config overrides env vars" do
      AdminGate.configure do |config|
        config.user = "explicit_user"
        config.password = "explicit_pass"
      end

      creds = AdminGate.configuration.resolve_credentials

      expect(creds[:user]).to eq("explicit_user")
      expect(creds[:password]).to eq("explicit_pass")
    end
  end
end
