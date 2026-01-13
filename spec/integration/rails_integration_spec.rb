# frozen_string_literal: true

require "spec_helper"

# Load Rails and ensure railtie is loaded
ENV["RAILS_ENV"] = "test"
require "rails"
require "action_controller/railtie"
require "admin_gate"
AdminGate.load_railtie!

# Load dummy app
require File.expand_path("../dummy/config/environment", __dir__)
require "rspec/rails"

RSpec.describe "Rails Integration", type: :request do
  before do
    AdminGate.reset!
    Rails.application.reload_routes!
  end

  describe "public routes" do
    it "allows access to root" do
      get "/"

      expect(response).to have_http_status(:ok)
      expect(response.body).to eq("Welcome")
    end

    it "allows access to public action" do
      get "/public"

      expect(response).to have_http_status(:ok)
      expect(response.body).to eq("Public")
    end
  end

  describe "protected routes" do
    # Routes are mounted at /admin/engine and /admin/monitoring due to scope

    context "without credentials" do
      it "returns 401 for admin engine" do
        get "/admin/engine"

        expect(response).to have_http_status(:unauthorized)
      end

      it "returns 401 for monitoring" do
        get "/admin/monitoring"

        expect(response).to have_http_status(:unauthorized)
      end
    end

    context "with credentials configured" do
      before do
        AdminGate.configure do |config|
          config.user = "admin"
          config.password = "secret"
        end
      end

      it "allows access with valid credentials" do
        get "/admin/engine", headers: basic_auth_header("admin", "secret")

        expect(response).to have_http_status(:ok)
        expect(response.body).to eq("FakeAdminEngine OK")
      end

      it "allows access to monitoring with valid credentials" do
        get "/admin/monitoring", headers: basic_auth_header("admin", "secret")

        expect(response).to have_http_status(:ok)
        expect(response.body).to eq("FakeMonitoringEngine OK")
      end

      it "denies access with invalid credentials" do
        get "/admin/engine", headers: basic_auth_header("wrong", "wrong")

        expect(response).to have_http_status(:unauthorized)
      end

      it "denies access without credentials" do
        get "/admin/engine"

        expect(response).to have_http_status(:unauthorized)
      end
    end

    context "with env var credentials" do
      before do
        ENV["ADMIN_GATE_USER"] = "env_admin"
        ENV["ADMIN_GATE_PASSWORD"] = "env_secret"
      end

      it "allows access with env var credentials" do
        get "/admin/engine", headers: basic_auth_header("env_admin", "env_secret")

        expect(response).to have_http_status(:ok)
      end
    end

    context "with custom authenticator" do
      before do
        AdminGate.configure do |config|
          config.authenticator = ->(user, password, env) {
            user == "custom_user" && password == "custom_pass"
          }
        end
      end

      it "uses custom authenticator" do
        get "/admin/engine", headers: basic_auth_header("custom_user", "custom_pass")

        expect(response).to have_http_status(:ok)
      end

      it "rejects other credentials" do
        get "/admin/engine", headers: basic_auth_header("admin", "secret")

        expect(response).to have_http_status(:unauthorized)
      end
    end
  end

  describe "nested paths" do
    before do
      AdminGate.configure do |config|
        config.user = "admin"
        config.password = "secret"
      end
    end

    it "protects nested paths under mounted engine" do
      get "/admin/engine/some/nested/path", headers: basic_auth_header("admin", "secret")

      expect(response).to have_http_status(:ok)
    end

    it "requires auth for nested paths" do
      get "/admin/engine/some/nested/path"

      expect(response).to have_http_status(:unauthorized)
    end
  end

  private

  def basic_auth_header(user, password)
    credentials = ActionController::HttpAuthentication::Basic.encode_credentials(user, password)
    { "HTTP_AUTHORIZATION" => credentials }
  end
end
