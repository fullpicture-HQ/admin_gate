# frozen_string_literal: true

# Fake engines for testing (only define once)
unless defined?(FakeAdminEngine)
  FakeAdminEngine = ->(env) { [200, { "Content-Type" => "text/plain" }, ["FakeAdminEngine OK"]] }
end

unless defined?(FakeMonitoringEngine)
  FakeMonitoringEngine = ->(env) { [200, { "Content-Type" => "text/plain" }, ["FakeMonitoringEngine OK"]] }
end

Rails.application.routes.draw do
  with_admin_gate(root: "admin") do
    mount FakeAdminEngine, at: "/engine"
    mount FakeMonitoringEngine, at: "/monitoring"
  end

  get "public" => "application#public_action"
  root to: "application#index"
end
