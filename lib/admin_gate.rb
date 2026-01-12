# frozen_string_literal: true

require_relative "admin_gate/version"
require_relative "admin_gate/configuration"
require_relative "admin_gate/routes"
require_relative "admin_gate/middleware"

module AdminGate
  class << self
    def configuration
      @configuration ||= Configuration.new
    end

    def configure
      yield configuration
    end

    def reset!
      @configuration = Configuration.new
      Routes.reset!
    end

    def load_railtie!
      return if @railtie_loaded
      return unless defined?(Rails::Railtie)

      require_relative "admin_gate/railtie"
      @railtie_loaded = true
    end
  end
end

AdminGate.load_railtie!
