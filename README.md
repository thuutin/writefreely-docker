# Self-host WriteFreely with Docker

This repository builds [WriteFreely v0.17.3](https://github.com/writefreely/writefreely/tree/v0.17.3) from source and runs one blog with SQLite. Docker keeps the configuration, database, and encryption keys in the `writefreely-data` volume. A reverse proxy provides HTTPS. GitHub Actions builds the image on pull requests and publishes it to `ghcr.io/thuutin/writefreely-docker` on pushes to `main` and version tags.

## Start a blog

Install Docker with the Compose plugin. Set up a public domain and an HTTPS reverse proxy on the same host before opening the blog.

1. Set `WRITEFREELY_ADMIN_USER` and `WRITEFREELY_ADMIN_PASSWORD` in the container environment and set `WRITEFREELY_HOST` to the public URL, including `https://` (for example `https://tintran.me`). Supply the site settings described below.

2. Build the image.

   ```sh
   docker compose build
   ```

3. Start the container. First start writes `/data/config.ini`, initializes the SQLite schema, generates encryption keys in `/data/keys`, and creates the admin account. It does this only when neither config nor database exists. Later starts keep existing configuration, blog data, keys, and credentials; changing environment variables does not rewrite an initialized config.

   ```sh
   docker compose up -d
   ```

4. Point your HTTPS reverse proxy at `127.0.0.1:8080`. Preserve the `Host` header and forward `X-Forwarded-Proto: https` and the client IP in `X-Forwarded-For`. For example, Caddy can use `reverse_proxy 127.0.0.1:8080`.

Open the public URL and sign in with the credentials you entered during setup. Use `docker compose logs -f app` to inspect startup errors.

## Configuration

The first start reads these variables and saves their values in `/data/config.ini`. Defaults are shown below. Boolean values use `true` or `false`.

| Variable | Default | WriteFreely setting |
| --- | --- | --- |
| `WRITEFREELY_BIND_HOST` | `0.0.0.0` | Server bind address |
| `WRITEFREELY_BIND_PORT` | `8080` | Server port |
| `WRITEFREELY_SITE_NAME` | `WriteFreely` | Site name |
| `WRITEFREELY_SITE_DESCRIPTION` | `A place to write.` | Site description |
| `WRITEFREELY_HOST` | `http://localhost:8080` | Public URL, including scheme |
| `WRITEFREELY_SINGLE_USER` | `true` | Single user mode |
| `WRITEFREELY_OPEN_REGISTRATION` | `false` | Open registration |
| `WRITEFREELY_FEDERATION` | `true` | Federation |
| `WRITEFREELY_PUBLIC_STATS` | `true` | Public statistics |
| `WRITEFREELY_LOCAL_TIMELINE` | `false` | Local timeline |
| `WRITEFREELY_USER_INVITES` | empty | Invite policy (``, `admin`, or `users`) |
| `WRITEFREELY_ADMIN_USER` | required on first start | Initial admin username |
| `WRITEFREELY_ADMIN_PASSWORD` | required on first start | Initial admin password |

An existing `/data` volume is never initialized over. If only one of `config.ini` and `writefreely.db` exists, startup stops with a clear error and leaves the volume untouched. Back up before upgrading. Apply release-specific database steps explicitly with `docker compose run --rm app db migrate` when the upstream release requires them; a migration error stops that command and should be resolved before starting the upgraded server. Keep the same `/data` volume and matching keys when upgrading.

To use the published image instead of building locally, set `WRITEFREELY_VERSION` in `.env` to a published version and run `docker compose pull` before `docker compose up -d`. Stable version tags also update the `latest` tag. A new GHCR package is private by default; change its visibility in the package settings if you want anonymous users to pull it.

## Back up the blog

Stop the app before archiving the volume so SQLite has a consistent state. Store the archive securely because it contains your configuration, account data, and encryption keys.

```sh
docker compose stop app
docker compose run --rm --no-deps --entrypoint tar app -C /data -cf - . > writefreely-backup.tar
docker compose start app
```

To restore, stop the app and use a new Compose project name. Compose creates an empty volume for the restored blog and leaves the old volume intact. Keep the `keys/` directory with its matching database. After restoring, set `COMPOSE_PROJECT_NAME=writefreely-restored` in your local `.env` file so the usual backup, upgrade, and log commands continue to target the restored blog.

```sh
docker compose stop app
docker compose -p writefreely-restored run --rm -T --no-deps --entrypoint tar app -C /data -xf - < writefreely-backup.tar
docker compose -p writefreely-restored up -d
```

## Upgrade WriteFreely

Update `WRITEFREELY_REF` and `WRITEFREELY_COMMIT` in the Dockerfile to a matching upstream release tag and commit. Set `WRITEFREELY_VERSION` in a local `.env` file to the same version without the leading `v` (for example, `0.17.4`). Compose uses that value for the image tag, so the new release keeps a separate image from the previous one. After the backup, rebuild locally or push the matching Git tag to publish through GitHub Actions, then run any database migration required by that WriteFreely release before starting it.

```sh
docker compose stop app
docker compose build --pull
docker compose run --rm app db migrate
docker compose up -d
```

Read the [upstream release notes](https://github.com/writefreely/writefreely/releases) for version-specific migration instructions. Keep the previous `WRITEFREELY_VERSION` value to roll back to its image if needed. The image pins upstream source but package repositories and build dependencies can change; retain the image used for your last working deployment until the upgrade is confirmed.

When upgrading from v0.17.2, back up the database and follow the [v0.17.3 security guidance](https://github.com/writefreely/writefreely/releases/tag/v0.17.3). Upstream recommends revoking existing API tokens after the upgrade. Clearing the `accesstokens` table signs API clients out. See the release notes for the SQLite command and optional session key rotation.

## Credits

[WriteFreely](https://writefreely.org) is built by Matt Baer and the [WriteFreely contributors](https://github.com/writefreely/writefreely/blob/v0.17.3/AUTHORS.md). This image builds their work from source under the [GNU Affero General Public License v3](https://github.com/writefreely/writefreely/blob/v0.17.3/LICENSE).

The container design also draws inspiration from Gergely Nagy's [writefreely-docker](https://git.madhouse-project.org/algernon/writefreely-docker), which uses a multistage build and stores SQLite data, configuration, and keys in `/data`.

The publishing workflow uses [Docker's GitHub Actions](https://github.com/docker) and [GitHub's checkout action](https://github.com/actions/checkout).
