# frozen_string_literal: true

require "bundler/setup"
require "rack/test"
require "securerandom"
require "fileutils"

# Generate dummy app credentials key if missing (not committed to repo)
dummy_key_path = File.expand_path("dummy/config/credentials/test.key", __dir__)
unless File.exist?(dummy_key_path)
  FileUtils.mkdir_p(File.dirname(dummy_key_path))
  File.write(dummy_key_path, SecureRandom.hex(16))
end

RSpec.configure do |config|
  config.expect_with :rspec do |expectations|
    expectations.include_chain_clauses_in_custom_matcher_descriptions = true
  end

  config.mock_with :rspec do |mocks|
    mocks.verify_partial_doubles = true
  end

  config.shared_context_metadata_behavior = :apply_to_host_groups
  config.filter_run_when_matching :focus
  config.disable_monkey_patching!
  config.warnings = true
  config.order = :random
  Kernel.srand config.seed

  config.before do
    if defined?(AdminGate)
      AdminGate.reset!
    end
    # Clear env vars between tests
    ENV.delete("ADMIN_GATE_USER")
    ENV.delete("ADMIN_GATE_PASSWORD")
  end
end
