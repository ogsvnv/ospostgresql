# Operations

Run the CLI as root. Use `ospostgresql` for the menu and `ospostgresql help` for the command list. The default directories are /opt/ospostgresql (code), /etc/ospostgresql (private config and secrets) and /var/lib/ospostgresql (persistent state). Set APP_DIR, CONF_DIR, DATA_DIR or BACKUP_DIR before first installation to override them. The installation supports one stack per Linux host. Protect parent directories against writes by other users.

## Lifecycle

Use systemctl start/stop/restart ospostgresql. Use the CLI for status, logs and diagnostics. Restarting Docker or a host should go through the unit. A missing marker, changed mount identity or missing PostgreSQL control file prevents startup. After a disk migration, stop the unit, copy all state preserving numeric owners and permissions, verify backups and file contents, then record the verified new mount using the same findmnt command used by install.sh. Keep the old disk until the restore drill passes. Direct docker start or compose up bypasses the guard.

If the first pull fails, correct registry connectivity and rerun the installer with the same paths. The installer consumes a one-time initialization marker immediately before starting PostgreSQL. If interrupted during init, it stops for manual inspection. Preserve partial state and secrets before recovery.

## Backups and recovery

Open Databasus through the SSH tunnel immediately after installation, register the initial administrator and store the downloaded master key offline. Add a PostgreSQL logical backup target for each application: host postgres, port 5432, database and credentials of the application owner. For remote targets use the remote server address and enable certificate verification. Configure storage, schedule, retention and failure notifications. Run a backup now and restore into a disposable target. Verify application records and access. Keep an off-host copy and store the Databasus master key separately. Back up the Databasus state directory while its service is stopped, together with configuration and application credentials. A database dump alone does not recover scheduling or keys.

For a manual logical restore run the following. The archive includes database objects and data. The restored objects belong to the new owner. Grants, global roles and server configuration require separate recovery.

```bash
sudo ospostgresql backup create inventory
sudo ospostgresql db create inventory_test
sudo ospostgresql backup restore inventory_test /absolute/path/to/inventory-XXXXXXXX.dump
```

Use trusted dumps only. Verify representative queries and row counts before switching applications. Retain the original database until validation completes. For Linux or remote migrations, use pg_dump -Fc from a client compatible with the source, review extensions and collations, and rehearse on an empty target. Stop writers and repeat the dump before cutover.

## Configuration and troubleshooting

Set COMPOSE_PROFILES to admin, backup, both comma-separated, or core in the installer. Set ADMIN_PORT and BACKUP_PORT for conflicts. The minimal, balanced and performance profiles use PostgreSQL container memory limits of 1, 3 and 6 GiB respectively. Allow additional memory for both web services and the OS. Inspect /etc/ospostgresql/postgresql.conf and adjust work_mem and max_connections to the actual workload. Run config validate before restarting. In a database where query statistics are required, enable pg_stat_statements with CREATE EXTENSION as an administrator.

For a startup failure examine journalctl -u ospostgresql -b, the output of status, df -h, and the mount identity. A full disk, port collision or an upstream image pull failure requires a different remedy from missing storage. Keep data and configuration when removing the service: disable and stop the unit first, run docker compose down with the installed compose file and env file, then remove the installed unit and CLI symlink. Keep snapshots before changing image tags. Major PostgreSQL upgrades require a tested migration to a new cluster.

From the source checkout run `sudo bash uninstall.sh --keep-data` to remove the unit, project containers and installed CLI. The data, configuration and backups remain at their configured locations.

## Additional logins

Run `sudo ospostgresql user create analyst inventory` to grant read access to existing tables in the public schema and future tables created there by the inventory owner. Run `sudo ospostgresql user password analyst` to rotate the password, then update the consuming application's secret. The CLI prints the protected credential path. To delete a managed database, provide its name twice: `sudo ospostgresql db delete inventory_test --confirm=inventory_test`. First disconnect clients and verify a backup. This operation retains the login role for explicit administrator review.
