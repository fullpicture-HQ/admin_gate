# frozen_string_literal: true

require 'set'

module AdminGate
  # Thread-safe registry for protected paths
  module Routes
    @mutex = Mutex.new
    @paths = Set.new

    class << self
      def paths
        @mutex.synchronize { @paths.to_a.freeze }
      end

      def add(path)
        return if path.nil?

        normalized = path.to_s.sub(%r{\A/}, '')
        @mutex.synchronize { @paths.add(normalized) }
      end

      def reset!
        @mutex.synchronize { @paths.clear }
      end

      def include?(path)
        normalized = path.to_s.sub(%r{\A/}, '')
        @mutex.synchronize { @paths.include?(normalized) }
      end

      def size
        @mutex.synchronize { @paths.size }
      end
    end
  end

  # DSL extension for Rails router
  module DslExtension
    # Protect routes under a path prefix with HTTP Basic Auth
    #
    # @param root [String] Path prefix to protect
    # @param scope [Boolean, Hash] Scoping behavior:
    #   - true: wrap block in scope(root) (default)
    #   - false: no scoping, manage paths yourself
    #   - { path: "custom" }: wrap block in scope("custom")
    #
    # @example Protect mounted engines under a common prefix
    #   with_admin_gate(root: "mission_control") do
    #     mount MissionControl::Jobs::Engine, at: "/jobs"      # → /mission_control/jobs
    #     mount ActiveStorageDashboard::Engine, at: "/storage" # → /mission_control/storage
    #   end
    #
    # @example Protect regular routes
    #   with_admin_gate(root: "admin") do
    #     resources :users
    #     resources :settings
    #   end
    #
    # @example Without auto-scoping (manage paths yourself)
    #   with_admin_gate(root: "sidekiq", scope: false) do
    #     mount Sidekiq::Web, at: "/sidekiq"
    #   end
    #
    # @example Custom scope path (different from protected root)
    #   with_admin_gate(root: "admin", scope: { path: "backend" }) do
    #     resources :users  # → /backend/users, but /admin/* is protected
    #   end
    #
    def with_admin_gate(root:, scope: true, &block)
      AdminGate::Routes.add(root)

      return unless block_given?

      case scope
      when false
        instance_eval(&block)
      when Hash
        scope(scope[:path], &block)
      else
        scope(root, &block)
      end
    end
  end
end
