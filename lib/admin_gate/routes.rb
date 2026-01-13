# frozen_string_literal: true

require "set"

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

        normalized = path.to_s.sub(%r{\A/}, "")
        @mutex.synchronize { @paths.add(normalized) }
      end

      def reset!
        @mutex.synchronize { @paths.clear }
      end

      def include?(path)
        normalized = path.to_s.sub(%r{\A/}, "")
        @mutex.synchronize { @paths.include?(normalized) }
      end

      def size
        @mutex.synchronize { @paths.size }
      end
    end
  end

  # DSL extension for Rails router
  module DslExtension
    def with_admin_gate(&block)
      original_mount = method(:mount)

      # Temporarily override mount to register paths
      singleton_class.silence_redefinition_of_method(:mount) if singleton_class.respond_to?(:silence_redefinition_of_method)
      define_singleton_method(:mount) do |app, at: nil, **options|
        AdminGate::Routes.add(at) if at
        original_mount.call(app, at: at, **options)
      end

      instance_eval(&block)

      # Restore original mount
      singleton_class.silence_redefinition_of_method(:mount) if singleton_class.respond_to?(:silence_redefinition_of_method)
      define_singleton_method(:mount, original_mount)
    end
  end
end
