# Architecture and roadmap

PostgreSQL joins the management network and a separate application network. A host PostgreSQL port is unnecessary. pgAdmin and Databasus join the management network and publish only loopback HTTP ports. External databases can be registered in either UI when the server has an authorized route to them. Bind mounts expose the storage layout to host backup tools. The PostgreSQL 18 image mounts its versioned cluster beneath /var/lib/postgresql. All containers use restart policy "no" so systemd controls storage checks. Configuration and one-time passwords live outside Git.

The v0.1 milestone covers install, per-application provisioning, systemd, the two management tools, basic diagnostics and a logical dump/restore drill. The roadmap adds role management and optional PgBouncer in v0.2, advanced recovery in v0.3, monitoring in v0.4, migration tooling in v0.5 and multi-server deployment in v0.6. PgBouncer transaction pooling requires application compatibility testing. The CI runner tests Linux amd64. ARM64 and minimum hardware requirements need separate runtime validation.

## Upstream references

- [PostgreSQL official image and versioned storage](https://hub.docker.com/_/postgres) and [PostgreSQL license](https://www.postgresql.org/about/licence/)
- [pgAdmin container deployment](https://www.pgadmin.org/docs/pgadmin4/latest/container_deployment.html) and [license](https://www.pgadmin.org/licence/)
- [Databasus images, backup and Apache 2.0 license](https://github.com/databasus/databasus)
- [Compose profiles](https://docs.docker.com/compose/how-tos/profiles/)
- [PgBouncer feature compatibility](https://www.pgbouncer.org/features.html)
- [Comparable Compose deployment for PostgreSQL and pgAdmin](https://github.com/khezen/compose-postgres)
