# frozen_string_literal: true

require "spec_helper"
require "admin_gate"

RSpec.describe AdminGate do
  describe ".configuration" do
    it "returns a Configuration instance" do
      expect(described_class.configuration).to be_a(AdminGate::Configuration)
    end

    it "returns the same instance on subsequent calls" do
      expect(described_class.configuration).to be(described_class.configuration)
    end
  end

  describe ".configure" do
    it "yields the configuration" do
      described_class.configure do |config|
        config.realm = "Test Realm"
      end

      expect(described_class.configuration.realm).to eq("Test Realm")
    end
  end

  describe ".reset!" do
    it "resets configuration to defaults" do
      described_class.configure { |c| c.realm = "Custom" }
      described_class.reset!

      expect(described_class.configuration.realm).to eq("Admin")
    end

    it "clears registered routes" do
      AdminGate::Routes.add("sidekiq")
      described_class.reset!

      expect(AdminGate::Routes.paths).to be_empty
    end
  end
end
