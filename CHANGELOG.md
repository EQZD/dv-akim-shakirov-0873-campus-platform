# Changelog

Notable changes to the Conference Papers Platform are recorded here.

## [1.1.0] - 2026-12-18

### Added
- PostgreSQL role migration guidance and a read-only least-privilege audit.
- `DB_AUTO_CREATE` setting so production can leave schema changes to an admin role.
- Restore-target checks that refuse the application database and non-empty test databases.

### Fixed
- PostgreSQL backup client version now matches the PostgreSQL server major version.

### Changed
- Kubernetes disables application-driven schema creation; local development keeps it enabled by default.
