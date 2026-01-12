# AdminGate

HTTP Basic Auth protection for mounted Rails engines (Sidekiq, PgHero, MissionControl, etc.)

## Installation

Add to your Gemfile:

```ruby
gem "admin_gate"
```

Then run:

```bash
bundle install
```

## Quick Start

1. Add credentials:

```yaml
# config/credentials.yml.enc (via: rails credentials:edit)
admin_gate:
  user: admin
  password: your_secure_password
```

2. Protect your routes:

```ruby
# config/routes.rb
Rails.application.routes.draw do
  with_admin_gate do
    mount Sidekiq::Web, at: "sidekiq"
    mount PgHero::Engine, at: "pghero"
  end
end
```

That's it. Routes inside `with_admin_gate` now require HTTP Basic Auth.

## Configuration

### Custom credentials path

```ruby
# config/initializers/admin_gate.rb
AdminGate.configure do |config|
  config.credentials_path = [:my_app, :admin_auth]
  # Reads from credentials.my_app.admin_auth.user / .password
end
```

### Environment variables

No configuration needed. Falls back automatically:

```bash
ADMIN_GATE_USER=admin ADMIN_GATE_PASSWORD=secret rails s
```

### Explicit credentials

```ruby
AdminGate.configure do |config|
  config.user = "admin"
  config.password = Rails.application.credentials.some_password
end
```

### Custom authenticator

For database lookups, LDAP, or other auth strategies:

```ruby
AdminGate.configure do |config|
  config.authenticator = ->(user, password, env) {
    admin = AdminUser.find_by(email: user)
    admin&.authenticate(password).present?
  }
end
```

### Custom realm

The realm is shown in the browser's login dialog:

```ruby
AdminGate.configure do |config|
  config.realm = "My App Admin"
end
```

### Development mode

```ruby
AdminGate.configure do |config|
  if Rails.env.development?
    config.user = "dev"
    config.password = "dev"
  end
end
```

### Disable protection entirely

To bypass authentication in specific environments:

```ruby
AdminGate.configure do |config|
  config.enabled = Rails.env.production?
end
```

For per-request control, use a proc that receives the Rack env:

```ruby
AdminGate.configure do |config|
  # Disable for health checks
  config.enabled = ->(env) { env["PATH_INFO"] !~ %r{\A/health} }

  # Disable for internal IPs
  config.enabled = ->(env) {
    request = Rack::Request.new(env)
    !request.ip.start_with?("10.")
  }
end
```

When `enabled` is `false` or the proc returns falsy, requests pass through without authentication.

### Disable boot validation

By default, AdminGate raises an error at boot if credentials are missing. Disable for CI/test:

```ruby
AdminGate.configure do |config|
  config.raise_on_missing = false
end
```

### Custom path matcher

By default, AdminGate protects exact paths and their children (e.g., `/admin` and `/admin/*`), but not similar prefixes like `/admin-panel`.

To customize path matching:

```ruby
AdminGate.configure do |config|
  # Prefix matching (protects /admin, /admin-panel, /administrator, etc.)
  config.path_matcher = ->(request_path, protected_path) {
    request_path.start_with?("/#{protected_path}")
  }

  # Regex-based matching
  config.path_matcher = ->(request_path, protected_path) {
    request_path.match?(/\A\/#{Regexp.escape(protected_path)}(\/|\z)/)
  }
end
```

The matcher receives `(request_path, protected_path)` and should return `true` if the request should be protected.

## Credential Resolution Order

1. Custom `authenticator` proc (if set)
2. Explicit `user` / `password` in configuration
3. Rails credentials at `credentials_path`
4. Environment variables `ADMIN_GATE_USER` / `ADMIN_GATE_PASSWORD`

## License

MIT License. See [LICENSE.txt](LICENSE.txt).
