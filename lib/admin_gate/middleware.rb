# frozen_string_literal: true

require "rack/auth/basic"

module AdminGate
  class Middleware
    def initialize(app)
      @app = app
    end

    def call(env)
      return @app.call(env) unless config.enabled?(env)

      request = Rack::Request.new(env)

      if protected_path?(request.path)
        authenticate(env)
      else
        @app.call(env)
      end
    end

    private

    def config
      AdminGate.configuration
    end

    def protected_path?(path)
      matcher = config.path_matcher
      AdminGate::Routes.paths.any? { |p| matcher.call(path, p) }
    end

    def authenticate(env)
      creds = config.resolve_credentials

      if creds[:authenticator]
        authenticate_with_proc(env, creds[:authenticator])
      elsif creds[:user] && creds[:password]
        authenticate_with_basic(env, creds[:user], creds[:password])
      else
        misconfigured_response
      end
    end

    def authenticate_with_basic(env, user, password)
      auth = Rack::Auth::Basic.new(@app, config.realm) do |u, p|
        secure_compare(u, user) && secure_compare(p, password)
      end
      auth.call(env)
    end

    def authenticate_with_proc(env, authenticator)
      auth = Rack::Auth::Basic.new(@app, config.realm) do |u, p|
        authenticator.call(u, p, env)
      end
      auth.call(env)
    end

    def secure_compare(a, b)
      if defined?(ActiveSupport::SecurityUtils)
        ActiveSupport::SecurityUtils.secure_compare(a.to_s, b.to_s)
      else
        Rack::Utils.secure_compare(a.to_s, b.to_s)
      end
    end

    def misconfigured_response
      [
        401,
        {
          "Content-Type" => "text/plain",
          "WWW-Authenticate" => %(Basic realm="#{config.realm}")
        },
        ["AdminGate: credentials not configured"]
      ]
    end
  end
end
