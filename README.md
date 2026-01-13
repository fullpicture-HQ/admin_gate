# AdminGate

Declarative HTTP Basic Auth for Rails routes. Protect mounted engines and namespaces without touching controllers.

## The Problem

Rails' built-in `http_basic_authenticate_with` works at the controller level:

```ruby
class AdminController < ApplicationController
  http_basic_authenticate_with name: "admin", password: "secret"
end
```

This doesn't work for mounted Rack applications like Sidekiq, PgHero, or MissionControl - they don't inherit from your controllers. You'd need to monkey-patch each engine or wrap them in custom controllers.

## The Solution

AdminGate operates at the Rack middleware level, intercepting requests before they reach Rails routing. You declare protection directly in `routes.rb`, right where you define the routes:

```ruby
with_admin_gate(root: "admin") do
  mount Sidekiq::Web, at: "/sidekiq"
  mount PgHero::Engine, at: "/pghero"
end
```

- Works with any mounted Rack app or Rails engine
- Works with regular Rails routes (namespaces, resources)
- Single place to manage auth for admin routes
- Flexible credential sources (Rails credentials, env vars, custom authenticator)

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
  # Protect mounted engines under a common prefix
  with_admin_gate(root: "admin") do
    mount Sidekiq::Web, at: "/sidekiq"
    mount PgHero::Engine, at: "/pghero"
  end
  # Routes become: /admin/sidekiq, /admin/pghero
end
```

That's it. Routes inside `with_admin_gate` now require HTTP Basic Auth.

## Usage

### Protect mounted engines

```ruby
# Routes scoped under /mission_control
with_admin_gate(root: "mission_control") do
  mount MissionControl::Jobs::Engine, at: "/jobs"      # → /mission_control/jobs
  mount ActiveStorageDashboard::Engine, at: "/storage" # → /mission_control/storage
end
```

### Protect regular routes

```ruby
# Routes scoped under /admin
with_admin_gate(root: "admin") do
  resources :users
  resources :settings
end
# Routes become: /admin/users, /admin/settings
```

### Without auto-scoping

Use `scope: false` when you want to manage paths yourself:

```ruby
with_admin_gate(root: "sidekiq", scope: false) do
  mount Sidekiq::Web, at: "/sidekiq"
end
```

### Custom scope path

Use `scope: { path: "..." }` when the URL prefix differs from the protected root:

```ruby
with_admin_gate(root: "admin", scope: { path: "backend" }) do
  resources :users  # → /backend/users
end
# Protects /admin/*, routes live at /backend/*
```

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
