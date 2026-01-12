# frozen_string_literal: true

module AdminGate
  class MissingCredentialsError < StandardError; end

  # Default path matcher: exact match or path prefix with boundary
  # Protects /admin and /admin/*, but not /admin-panel
  DEFAULT_PATH_MATCHER = ->(request_path, protected_path) {
    request_path == "/#{protected_path}" || request_path.start_with?("/#{protected_path}/")
  }

  class Configuration
    attr_accessor :realm, :credentials_path, :user, :password, :authenticator, :path_matcher, :enabled
    attr_writer :raise_on_missing

    def initialize
      @realm = "Admin"
      @credentials_path = [:admin_gate]
      @user = nil
      @password = nil
      @authenticator = nil
      @path_matcher = DEFAULT_PATH_MATCHER
      @raise_on_missing = true
      @enabled = true
    end

    # Accepts boolean or proc. Proc receives (env) for per-request evaluation.
    def enabled?(env = nil)
      case @enabled
      when Proc then @enabled.call(env)
      else !!@enabled
      end
    end

    def raise_on_missing?
      @raise_on_missing
    end

    # Resolve credentials with priority:
    # 1. Custom authenticator proc
    # 2. Explicit user/password
    # 3. Rails credentials at path
    # 4. Environment variables
    def resolve_credentials
      return { authenticator: authenticator } if authenticator

      u = user || dig_credentials(:user) || ENV["ADMIN_GATE_USER"]
      p = password || dig_credentials(:password) || ENV["ADMIN_GATE_PASSWORD"]

      { user: u, password: p }
    end

    def validate!
      return if authenticator

      creds = resolve_credentials
      return if creds[:user] && creds[:password]

      message = <<~MSG
        AdminGate credentials not configured. Set via:
        1) Rails credentials at `#{Array(credentials_path).join('.')}.user` and `.password`
        2) Environment variables ADMIN_GATE_USER and ADMIN_GATE_PASSWORD
        3) AdminGate.configure { |c| c.user = '...'; c.password = '...' }
        4) AdminGate.configure { |c| c.authenticator = ->(u, p, env) { ... } }
        Or disable this check: AdminGate.configure { |c| c.raise_on_missing = false }
      MSG
      raise MissingCredentialsError, message.gsub(/\s+/, " ").strip
    end

    private

    def dig_credentials(key)
      return nil unless defined?(Rails) && Rails.application&.credentials

      path = Array(credentials_path) + [key]
      path.reduce(Rails.application.credentials) { |creds, k| creds&.send(:[], k) }
    end
  end
end
