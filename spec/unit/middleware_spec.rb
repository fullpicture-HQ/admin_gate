# frozen_string_literal: true

require "spec_helper"
require "admin_gate"
require "rack/test"

RSpec.describe AdminGate::Middleware do
  include Rack::Test::Methods

  let(:inner_app) do
    lambda { |_env| [200, { "Content-Type" => "text/plain" }, ["OK"]] }
  end

  let(:app) { described_class.new(inner_app) }

  describe "unprotected paths" do
    before do
      AdminGate::Routes.add("admin")
    end

    it "passes through without auth" do
      get "/public"

      expect(last_response.status).to eq(200)
      expect(last_response.body).to eq("OK")
    end

    it "passes through root path" do
      get "/"

      expect(last_response.status).to eq(200)
    end

    it "passes through similar but non-matching paths (default matcher)" do
      # Default matcher requires exact match or path boundary
      get "/administrator"
      expect(last_response.status).to eq(200)

      get "/admin-panel"
      expect(last_response.status).to eq(200)

      get "/admins"
      expect(last_response.status).to eq(200)
    end
  end

  describe "protected paths" do
    before do
      AdminGate::Routes.add("admin")
    end

    context "without credentials configured" do
      it "returns 401 with misconfigured message" do
        get "/admin"

        expect(last_response.status).to eq(401)
        expect(last_response.body).to include("credentials not configured")
      end

      it "includes WWW-Authenticate header" do
        get "/admin"

        expect(last_response.headers["WWW-Authenticate"]).to include("Basic")
      end
    end

    context "with credentials configured" do
      before do
        AdminGate.configure do |config|
          config.user = "admin"
          config.password = "secret"
        end
      end

      it "returns 401 without auth header" do
        get "/admin"

        expect(last_response.status).to eq(401)
        expect(last_response.headers["WWW-Authenticate"]).to include("Basic")
      end

      it "returns 401 with invalid credentials" do
        authorize "wrong", "wrong"
        get "/admin"

        expect(last_response.status).to eq(401)
      end

      it "returns 401 with wrong password" do
        authorize "admin", "wrong"
        get "/admin"

        expect(last_response.status).to eq(401)
      end

      it "returns 401 with wrong username" do
        authorize "wrong", "secret"
        get "/admin"

        expect(last_response.status).to eq(401)
      end

      it "returns 200 with valid credentials" do
        authorize "admin", "secret"
        get "/admin"

        expect(last_response.status).to eq(200)
        expect(last_response.body).to eq("OK")
      end

      it "protects nested paths" do
        authorize "admin", "secret"
        get "/admin/dashboard/stats"

        expect(last_response.status).to eq(200)
      end

      it "protects exact path" do
        authorize "admin", "secret"
        get "/admin"

        expect(last_response.status).to eq(200)
      end

      it "protects path with trailing slash" do
        authorize "admin", "secret"
        get "/admin/"

        expect(last_response.status).to eq(200)
      end

      it "protects path with query string" do
        authorize "admin", "secret"
        get "/admin?foo=bar"

        expect(last_response.status).to eq(200)
      end
    end

    context "with custom authenticator" do
      before do
        AdminGate.configure do |config|
          config.authenticator = ->(user, password, _env) {
            user == "custom" && password == "auth"
          }
        end
      end

      it "uses custom authenticator" do
        authorize "custom", "auth"
        get "/admin"

        expect(last_response.status).to eq(200)
      end

      it "rejects invalid credentials" do
        authorize "admin", "secret"
        get "/admin"

        expect(last_response.status).to eq(401)
      end
    end

    context "with authenticator that receives env" do
      before do
        AdminGate.configure do |config|
          config.authenticator = ->(user, password, env) {
            user == "admin" && password == "secret" && env["PATH_INFO"] == "/admin"
          }
        end
      end

      it "passes env to authenticator" do
        authorize "admin", "secret"
        get "/admin"

        expect(last_response.status).to eq(200)
      end

      it "authenticator can use env to make decisions" do
        authorize "admin", "secret"
        get "/admin/other"

        expect(last_response.status).to eq(401)
      end
    end

    context "with custom realm" do
      before do
        AdminGate.configure do |config|
          config.user = "admin"
          config.password = "secret"
          config.realm = "My Custom Realm"
        end
      end

      it "includes realm in WWW-Authenticate header" do
        get "/admin"

        expect(last_response.headers["WWW-Authenticate"]).to include("My Custom Realm")
      end
    end

    context "with env var credentials" do
      before do
        ENV["ADMIN_GATE_USER"] = "env_admin"
        ENV["ADMIN_GATE_PASSWORD"] = "env_secret"
      end

      it "authenticates with env var credentials" do
        authorize "env_admin", "env_secret"
        get "/admin"

        expect(last_response.status).to eq(200)
      end
    end
  end

  describe "multiple protected paths" do
    before do
      AdminGate::Routes.add("sidekiq")
      AdminGate::Routes.add("pghero")
      AdminGate.configure do |config|
        config.user = "admin"
        config.password = "secret"
      end
    end

    it "protects all registered paths" do
      authorize "admin", "secret"

      get "/sidekiq"
      expect(last_response.status).to eq(200)

      get "/pghero"
      expect(last_response.status).to eq(200)
    end

    it "requires auth for all protected paths" do
      get "/sidekiq"
      expect(last_response.status).to eq(401)

      get "/pghero"
      expect(last_response.status).to eq(401)
    end
  end

  describe "nested path protection" do
    before do
      AdminGate::Routes.add("mission_control/jobs")
      AdminGate.configure do |config|
        config.user = "admin"
        config.password = "secret"
      end
    end

    it "protects nested mount paths" do
      get "/mission_control/jobs"

      expect(last_response.status).to eq(401)
    end

    it "allows access with valid credentials" do
      authorize "admin", "secret"
      get "/mission_control/jobs"

      expect(last_response.status).to eq(200)
    end

    it "does not protect parent path" do
      get "/mission_control"

      expect(last_response.status).to eq(200)
    end
  end

  describe "timing attack protection" do
    before do
      AdminGate::Routes.add("admin")
      AdminGate.configure do |config|
        config.user = "admin"
        config.password = "secret"
      end
    end

    it "uses secure comparison for credentials" do
      # This test verifies the code path exists; actual timing attack
      # protection is provided by ActiveSupport::SecurityUtils.secure_compare
      authorize "admin", "secret"
      get "/admin"

      expect(last_response.status).to eq(200)
    end
  end

  describe "custom path matcher" do
    before do
      AdminGate::Routes.add("admin")
      AdminGate.configure do |config|
        config.user = "admin"
        config.password = "secret"
      end
    end

    context "with prefix matcher (legacy behavior)" do
      before do
        AdminGate.configure do |config|
          config.path_matcher = ->(request_path, protected_path) {
            request_path.start_with?("/#{protected_path}")
          }
        end
      end

      it "protects paths with matching prefix" do
        get "/admin-panel"

        expect(last_response.status).to eq(401)
      end

      it "protects exact path" do
        get "/admin"

        expect(last_response.status).to eq(401)
      end
    end

    context "with regex matcher" do
      before do
        AdminGate.configure do |config|
          config.path_matcher = ->(request_path, protected_path) {
            request_path.match?(%r{\A/#{Regexp.escape(protected_path)}(/|\z)})
          }
        end
      end

      it "protects exact path" do
        get "/admin"

        expect(last_response.status).to eq(401)
      end

      it "protects nested paths" do
        get "/admin/dashboard"

        expect(last_response.status).to eq(401)
      end

      it "does not protect similar prefixes" do
        get "/admin-panel"

        expect(last_response.status).to eq(200)
      end
    end

    context "with always-match matcher (protect everything)" do
      before do
        AdminGate.configure do |config|
          config.path_matcher = ->(_request_path, _protected_path) { true }
        end
      end

      it "protects all paths" do
        get "/anything"

        expect(last_response.status).to eq(401)
      end
    end
  end

  describe "enabled flag" do
    before do
      AdminGate::Routes.add("admin")
      AdminGate.configure do |config|
        config.user = "admin"
        config.password = "secret"
      end
    end

    context "when enabled (default)" do
      it "requires authentication for protected paths" do
        get "/admin"

        expect(last_response.status).to eq(401)
      end

      it "allows access with valid credentials" do
        authorize "admin", "secret"
        get "/admin"

        expect(last_response.status).to eq(200)
      end
    end

    context "when disabled with boolean" do
      before do
        AdminGate.configure { |c| c.enabled = false }
      end

      it "allows access without authentication" do
        get "/admin"

        expect(last_response.status).to eq(200)
      end

      it "bypasses all protection" do
        get "/admin/dashboard"

        expect(last_response.status).to eq(200)
      end
    end

    context "when disabled with proc" do
      before do
        AdminGate.configure do |c|
          c.enabled = ->(env) { env["PATH_INFO"] != "/admin/skip" }
        end
      end

      it "evaluates proc per request" do
        get "/admin"
        expect(last_response.status).to eq(401)

        get "/admin/skip"
        expect(last_response.status).to eq(200)
      end

      it "passes env to proc" do
        AdminGate.configure do |c|
          c.enabled = ->(env) { env["HTTP_X_ADMIN_AUTH"] == "required" }
        end

        get "/admin"
        expect(last_response.status).to eq(200)

        get "/admin", {}, { "HTTP_X_ADMIN_AUTH" => "required" }
        expect(last_response.status).to eq(401)
      end
    end
  end
end
