# frozen_string_literal: true

module AdminGate
  class Railtie < Rails::Railtie
    initializer "admin_gate.configure_routes" do
      ActionDispatch::Routing::Mapper.include(AdminGate::DslExtension)
    end

    initializer "admin_gate.add_middleware" do |app|
      app.middleware.use AdminGate::Middleware
    end

    config.after_initialize do
      cfg = AdminGate.configuration
      # Skip validation if enabled is a proc (runtime decision) or explicitly false
      enabled_at_boot = cfg.enabled.is_a?(Proc) ? true : cfg.enabled
      if enabled_at_boot && cfg.raise_on_missing? && AdminGate::Routes.paths.any?
        cfg.validate!
      end
    end
  end
end
