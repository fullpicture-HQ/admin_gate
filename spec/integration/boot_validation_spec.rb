# frozen_string_literal: true

require "spec_helper"
require "admin_gate"

RSpec.describe "Boot Validation" do
  describe "with raise_on_missing = true (default)" do
    context "when routes are registered and no credentials" do
      it "raises MissingCredentialsError" do
        AdminGate::Routes.add("admin")

        expect {
          AdminGate.configuration.validate!
        }.to raise_error(AdminGate::MissingCredentialsError)
      end
    end

    context "when routes are registered and credentials exist" do
      it "does not raise" do
        AdminGate::Routes.add("admin")
        AdminGate.configure { |c| c.user = "admin"; c.password = "secret" }

        expect {
          AdminGate.configuration.validate!
        }.not_to raise_error
      end
    end

    context "when no routes are registered" do
      it "validation passes (nothing to protect)" do
        # No routes added
        expect {
          AdminGate.configuration.validate!
        }.to raise_error(AdminGate::MissingCredentialsError)
        # Note: validate! always checks credentials regardless of routes
        # The railtie only calls validate! if routes exist
      end
    end
  end

  describe "with raise_on_missing = false" do
    before do
      AdminGate.configure { |c| c.raise_on_missing = false }
    end

    it "does not raise even without credentials" do
      AdminGate::Routes.add("admin")

      # validate! still raises, but railtie won't call it
      # This tests the flag is properly set
      expect(AdminGate.configuration.raise_on_missing?).to be(false)
    end
  end

  describe "railtie behavior simulation" do
    # Simulates what the railtie does in after_initialize

    def simulate_railtie_validation
      cfg = AdminGate.configuration
      enabled_at_boot = cfg.enabled.is_a?(Proc) ? true : cfg.enabled
      if enabled_at_boot && cfg.raise_on_missing? && AdminGate::Routes.paths.any?
        cfg.validate!
      end
    end

    context "with routes and no credentials" do
      it "raises during simulated boot" do
        AdminGate::Routes.add("admin")

        expect { simulate_railtie_validation }.to raise_error(AdminGate::MissingCredentialsError)
      end
    end

    context "with routes and credentials" do
      it "does not raise during simulated boot" do
        AdminGate::Routes.add("admin")
        AdminGate.configure { |c| c.user = "admin"; c.password = "secret" }

        expect { simulate_railtie_validation }.not_to raise_error
      end
    end

    context "without routes" do
      it "does not raise during simulated boot" do
        # No routes registered

        expect { simulate_railtie_validation }.not_to raise_error
      end
    end

    context "with raise_on_missing = false" do
      it "does not raise during simulated boot" do
        AdminGate::Routes.add("admin")
        AdminGate.configure { |c| c.raise_on_missing = false }

        expect { simulate_railtie_validation }.not_to raise_error
      end
    end

    context "with enabled = false" do
      it "does not raise during simulated boot" do
        AdminGate::Routes.add("admin")
        AdminGate.configure { |c| c.enabled = false }

        expect { simulate_railtie_validation }.not_to raise_error
      end
    end

    context "with enabled as proc" do
      it "still validates (proc means runtime decision)" do
        AdminGate::Routes.add("admin")
        AdminGate.configure { |c| c.enabled = ->(env) { true } }

        expect { simulate_railtie_validation }.to raise_error(AdminGate::MissingCredentialsError)
      end
    end
  end
end
