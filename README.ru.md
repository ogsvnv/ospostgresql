# OSPostgreSQL

Один экземпляр PostgreSQL 18 обслуживает несколько приложений. Каждому можно выдать собственную базу, роль и лимит подключений. pgAdmin и Databasus открываются через SSH-туннель.

```bash
git clone --branch v0.1.0 https://github.com/ogsvnv/ospostgresql.git
cd ospostgresql
bash install.sh --dry-run
sudo bash install.sh --check
sudo bash install.sh
sudo ospostgresql db create inventory 15
```

На хосте нужны Linux с systemd, Docker Engine и Compose v2, Git, OpenSSL, util-linux и iproute2. Для меню со стрелками установите whiptail. Подключите диск перед установкой и выберите на нём пустой подкаталог. Приложение подключается к сети `ospostgresql-apps`, хосту `postgres:5432`, базе `inventory` под одноимённой ролью. Пароль находится в `/etc/ospostgresql/secrets/app-inventory`.

С рабочего компьютера выполните `ssh -L 5050:127.0.0.1:5050 -L 4005:127.0.0.1:4005 user@server`. В pgAdmin на порту 5050 используйте email из установщика и пароль из файла secrets/pgadmin. В Databasus на порту 4005 создайте администратора, настройте расписание, сохраните ключ отдельно и проверьте восстановление в отдельную базу.

[Эксплуатация и восстановление](docs/operations.md) · [Архитектура](docs/architecture.md)
