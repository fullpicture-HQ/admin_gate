# frozen_string_literal: true

# Fake engine for testing
class FakeAdminEngine
  def self.call(env)
    [200, { "Content-Type" => "text/plain" }, ["FakeAdminEngine OK"]]
  end
end

class FakeMonitoringEngine
  def self.call(env)
    [200, { "Content-Type" => "text/plain" }, ["FakeMonitoringEngine OK"]]
  end
end

Rails.application.routes.draw do
  with_admin_gate do
    mount FakeAdminEngine, at: "admin_engine"
    mount FakeMonitoringEngine, at: "monitoring"
  end

  get "public" => "application#public_action"
  root to: "application#index"
end
