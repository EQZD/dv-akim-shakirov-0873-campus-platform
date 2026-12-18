# Changelog

Notable changes to the Conference Papers Platform are recorded here.

## [1.3.0] - 2026-12-18

### Added
- Weekly rotation of the application secret with Kubernetes synchronization and deployment readiness checks.
- Manual workflow option to run secret rotation on demand.

## [1.2.0] - 2026-12-18

### Fixed
- Database runtime permissions now keep table ownership with `admin` while `app_rw` receives only DML privileges.
- Added an explicit transactional check that `app_rw` cannot drop application tables.

### Added
- Scheduled application-secret rotation workflow with Kubernetes synchronization and readiness verification.

### Security
- The PostgreSQL runtime role receives DML grants but does not own application tables or create objects in `public`.
- The privilege audit checks ownership across all public tables and verifies role grants.

## [1.1.0] - 2026-12-18

### Added
- PostgreSQL role migration guidance and a read-only least-privilege audit.
- `DB_AUTO_CREATE` setting so production can leave schema changes to an admin role.
- Restore-target checks that refuse the application database and non-empty test databases.

### Fixed
- PostgreSQL backup client version now matches the PostgreSQL server major version.

### Changed
- Kubernetes disables application-driven schema creation; local development keeps it enabled by default.
