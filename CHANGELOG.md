# Changelog

All notable changes to this project will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.0.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [Unreleased]

## [0.1.0] - 2025-01-12

### Added

- Initial release
- `with_admin_gate` DSL for protecting mounted engines
- HTTP Basic Auth middleware
- Credential resolution: Rails credentials → environment variables
- Custom authenticator support
- Custom path matcher support
- `enabled` option (boolean or proc) for per-environment or per-request control
- Boot-time validation with `raise_on_missing` option
- Thread-safe routes registry
