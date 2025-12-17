# Changelog

All notable changes to this project will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.0.0/).

## [Latest]

### Added - Hue proxy auto-start in restart-airflow.sh

**Date**: 2025-12-12

- **Hue Proxy Check**: restart-airflow.sh now checks if Hue proxy is running on port 8889
  - Automatically starts `scripts/hue_proxy.py` if not running
  - Only runs if Hue Bridge IP and port are configured in terraform.tfvars
  - Verifies proxy started successfully before continuing
  - Provides clear status messages (already running, starting, started, failed)
  - Gracefully handles missing hue_proxy.py file with warning

### Added - Weather data backup and restore utilities

**Date**: 2025-12-12

- **Backup Scripts**: Created comprehensive backup/restore system for weather_observations data in DuckDB
  - `backup.sh` - Shell wrapper for easy backup from host machine
  - `restore.sh` - Shell wrapper for easy restore from host machine
  - `backup_weather_data.py` - Python script running inside Airflow Docker container
  - `restore_weather_data.py` - Python script running inside Airflow Docker container
- **Features**:
  - Timestamped JSON backups with metadata
  - Date range filtering (e.g., last 30 days)
  - Batch insert for performance (100 records per batch)
  - Safety confirmation prompts before destructive operations
  - Two restore modes: truncate (replace all) or append (add to existing)
  - Progress indicators and error handling
  - Timezone-aware datetime handling
- **Documentation**:
  - `BACKUP_RESTORE.md` - Comprehensive guide with use cases and troubleshooting
  - `BACKUP_QUICKSTART.md` - Quick reference for common tasks
  - Cron job examples for automated backups
  - Disaster recovery procedures

## [1.0.0] - 2025-12-04

### Changed - Update docs to have 'docker compose' instead of 'docker-compose'

**Commit**: ffd5e49

- Updated documentation to use modern `docker compose` syntax (without hyphen)
- Replaced all occurrences of `docker-compose` command with `docker compose`
- Ensures compatibility with Docker CLI conventions

### Added - Merge changelog branch into main with project history documentation

**Commit**: (merge)

- Added CHANGELOG.md documenting all commits to main branch
- Follows Keep a Changelog format for maintainability
- Provides one-line summaries for each commit from initial setup to latest features
- Includes detailed descriptions of major changes (MCP servers, extended thinking, 14-day weather stats, Slack integration)

### Added - MCP servers (git, docker, json), enable extended thinking, add 14-day weather stats, and Slack integration with comprehensive docs

**Commit**: e079c05

- **MCP Servers**: Configured Git, Docker, and JSON MCP servers in project scope for enhanced Claude Code development experience
- **Extended Thinking**: Enabled sequential thinking (`alwaysThinkingEnabled`) for deeper reasoning and problem-solving
- **14-Day Weather Statistics**: Updated weather DAG to track min, max, and average temperatures over 14 days with data availability warnings
- **Slack Integration**: Complete Slack webhook integration including:
  - `dags/common/slack_notifications.py` - SlackNotifier class with webhook management
  - Rich Block Kit message formatting for alerts and reports
  - Alert conditions (cold < 32°F, heat > 104°F, wind > 50 mph)
  - Comprehensive documentation (SLACK-SETUP.md, SLACK-QUICK-START.md, etc.)
  - OpenTofu infrastructure-as-code configuration
  - Setup scripts and checklists

## [0.9.0] - Earlier

### Added - Adding gmail setup.

**Commit**: 99be8e8

- Gmail/SMTP configuration for email-based weather notifications

### Changed - Migrate weather DAG from SMS to email notifications

**Commit**: dec8e47

- Converted notification system from SMS to email for weather alerts and reports

### Changed - Update connection settings.

**Commit**: cd6c63a

- Updated Airflow connection configuration settings

### Changed - Updating SMTP settings.

**Commit**: 81dc90e

- Updated SMTP server configuration for email delivery

### Fixed - Update to fix SMTP connection.

**Commit**: 6acd55d

- Fixed SMTP connection issues preventing email delivery

## [0.1.0] - Initial

### Added - Saving state

**Commit**: 0536d0f

- Saved project state checkpoint

### Added - Initial

**Commit**: d18e20f

- Initial project setup with Airflow, OpenTofu, and DuckDB foundation
