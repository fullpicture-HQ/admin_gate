# frozen_string_literal: true

require "spec_helper"
require "admin_gate"

RSpec.describe AdminGate::Configuration do
  subject(:config) { described_class.new }

  describe "defaults" do
    it "has realm 'Admin'" do
      expect(config.realm).to eq("Admin")
    end

    it "has credentials_path [:admin_gate]" do
      expect(config.credentials_path).to eq([:admin_gate])
    end

    it "has raise_on_missing true" do
      expect(config.raise_on_missing?).to be(true)
    end

    it "has enabled true" do
      expect(config.enabled?).to be(true)
    end

    it "has nil user, password, authenticator" do
      expect(config.user).to be_nil
      expect(config.password).to be_nil
      expect(config.authenticator).to be_nil
    end

    it "has default path_matcher" do
      expect(config.path_matcher).to eq(AdminGate::DEFAULT_PATH_MATCHER)
    end
  end

  describe "#enabled?" do
    context "with boolean" do
      it "returns true by default" do
        expect(config.enabled?).to be(true)
      end

      it "returns false when set to false" do
        config.enabled = false

        expect(config.enabled?).to be(false)
      end

      it "coerces truthy values" do
        config.enabled = "yes"

        expect(config.enabled?).to be(true)
      end

      it "coerces falsy values" do
        config.enabled = nil

        expect(config.enabled?).to be(false)
      end
    end

    context "with proc" do
      it "evaluates proc with env" do
        config.enabled = ->(env) { env && env["PATH_INFO"] != "/skip" }

        expect(config.enabled?({ "PATH_INFO" => "/admin" })).to be(true)
        expect(config.enabled?({ "PATH_INFO" => "/skip" })).to be(false)
      end

      it "receives nil env when called without argument" do
        config.enabled = ->(env) { env.nil? ? false : true }

        expect(config.enabled?).to be(false)
        expect(config.enabled?({})).to be(true)
      end
    end
  end

  describe "DEFAULT_PATH_MATCHER" do
    let(:matcher) { AdminGate::DEFAULT_PATH_MATCHER }

    it "matches exact path" do
      expect(matcher.call("/admin", "admin")).to be(true)
    end

    it "matches nested paths" do
      expect(matcher.call("/admin/dashboard", "admin")).to be(true)
      expect(matcher.call("/admin/users/123", "admin")).to be(true)
    end

    it "matches path with trailing slash" do
      expect(matcher.call("/admin/", "admin")).to be(true)
    end

    it "does not match similar prefixes" do
      expect(matcher.call("/admin-panel", "admin")).to be(false)
      expect(matcher.call("/administrator", "admin")).to be(false)
      expect(matcher.call("/admins", "admin")).to be(false)
    end

    it "does not match unrelated paths" do
      expect(matcher.call("/public", "admin")).to be(false)
      expect(matcher.call("/", "admin")).to be(false)
    end

    it "handles nested protected paths" do
      expect(matcher.call("/mission_control/jobs", "mission_control/jobs")).to be(true)
      expect(matcher.call("/mission_control/jobs/123", "mission_control/jobs")).to be(true)
      expect(matcher.call("/mission_control", "mission_control/jobs")).to be(false)
    end
  end

  describe "#path_matcher" do
    it "can be customized" do
      custom_matcher = ->(request_path, protected_path) { request_path.include?(protected_path) }
      config.path_matcher = custom_matcher

      expect(config.path_matcher).to eq(custom_matcher)
    end
  end

  describe "#resolve_credentials" do
    context "with authenticator" do
      it "returns authenticator" do
        auth_proc = ->(u, p, e) { true }
        config.authenticator = auth_proc

        expect(config.resolve_credentials).to eq({ authenticator: auth_proc })
      end
    end

    context "with explicit user/password" do
      it "returns user and password" do
        config.user = "admin"
        config.password = "secret"

        expect(config.resolve_credentials).to eq({ user: "admin", password: "secret" })
      end
    end

    context "with environment variables" do
      before do
        ENV["ADMIN_GATE_USER"] = "env_user"
        ENV["ADMIN_GATE_PASSWORD"] = "env_pass"
      end

      it "returns env vars" do
        expect(config.resolve_credentials).to eq({ user: "env_user", password: "env_pass" })
      end
    end

    context "with no credentials" do
      it "returns nil user and password" do
        expect(config.resolve_credentials).to eq({ user: nil, password: nil })
      end
    end

    context "priority order" do
      before do
        ENV["ADMIN_GATE_USER"] = "env_user"
        ENV["ADMIN_GATE_PASSWORD"] = "env_pass"
      end

      it "prefers explicit over env vars" do
        config.user = "explicit_user"
        config.password = "explicit_pass"

        expect(config.resolve_credentials).to eq({ user: "explicit_user", password: "explicit_pass" })
      end

      it "prefers authenticator over everything" do
        config.user = "explicit_user"
        config.password = "explicit_pass"
        auth_proc = ->(u, p, e) { true }
        config.authenticator = auth_proc

        expect(config.resolve_credentials).to eq({ authenticator: auth_proc })
      end
    end
  end

  describe "#validate!" do
    context "with authenticator" do
      it "does not raise" do
        config.authenticator = ->(u, p, e) { true }

        expect { config.validate! }.not_to raise_error
      end
    end

    context "with user and password" do
      it "does not raise" do
        config.user = "admin"
        config.password = "secret"

        expect { config.validate! }.not_to raise_error
      end
    end

    context "with env vars" do
      before do
        ENV["ADMIN_GATE_USER"] = "env_user"
        ENV["ADMIN_GATE_PASSWORD"] = "env_pass"
      end

      it "does not raise" do
        expect { config.validate! }.not_to raise_error
      end
    end

    context "with missing credentials" do
      it "raises MissingCredentialsError" do
        expect { config.validate! }.to raise_error(AdminGate::MissingCredentialsError)
      end

      it "includes helpful message" do
        expect { config.validate! }.to raise_error(/AdminGate credentials not configured/)
      end

      it "lists all configuration options in error" do
        expect { config.validate! }.to raise_error(/Rails credentials/)
        expect { config.validate! }.to raise_error(/ADMIN_GATE_USER/)
        expect { config.validate! }.to raise_error(/authenticator/)
      end
    end

    context "with only user (missing password)" do
      it "raises MissingCredentialsError" do
        config.user = "admin"

        expect { config.validate! }.to raise_error(AdminGate::MissingCredentialsError)
      end
    end

    context "with only password (missing user)" do
      it "raises MissingCredentialsError" do
        config.password = "secret"

        expect { config.validate! }.to raise_error(AdminGate::MissingCredentialsError)
      end
    end
  end

  describe "#raise_on_missing=" do
    it "can be set to false" do
      config.raise_on_missing = false

      expect(config.raise_on_missing?).to be(false)
    end
  end
end
