# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## What this is

A small Express 5 service (CommonJS, no build step) that accepts contact-form POSTs on `/send`, verifies a Google reCAPTCHA token, and emails the form via SMTP (nodemailer). Responses are JSend-style (`{ status: 'success' | 'fail', message? }`). Request fields and env vars are documented in `README.md`.

## Commands

- `npm install` then `npm run start`: run locally (listens on `PORT`, default 5000; needs a `.env`, see README)
- `npm run start:dev`: run under nodemon
- `docker build -t contact-form:test . && docker run --rm -p 8081:8081 --env-file .env contact-form:test`: run the production image (`PORT` defaults to 8081 in the image)

There are no tests and no linter; `npm test` is a placeholder that exits 1. The only automated check is the CI smoke test (below). To reproduce it locally, run the image with no `.env` and POST a bogus token: `curl -s -w '%{http_code}' -X POST http://localhost:8081/send -d 'name=CI&email=ci@example.com&subject=smoke&message=hi&token=bogus'` must return `400`.

## Architecture

- `server.js` just `require`s `endpoints/send.js`. Routes register by side effect: each endpoint module imports the shared `{ app, express }` from `express.js` and attaches handlers.
- `express.js` creates the app and calls `app.listen` at module load, so requiring it starts the server.
- `endpoints/send.js` tries `multiparty` first (multipart/form-data) and falls back to `req.body` (urlencoded). Every field value is coerced with `.toString()` because multiparty returns arrays. The client IP sent to reCAPTCHA comes from `X-Forwarded-For` when present (the service runs behind a proxy).
- `util/recaptcha.js` `validate()` resolves `false` on any error (including a missing secret) rather than throwing, which is why the unconfigured CI container answers 400.
- The env-var comment block at the top of `endpoints/send.js` is stale (`HOST`/`EMAIL`/`PASS`); the code and README use `SMTP_HOST`, `SMTP_PORT`, `SMTP_EMAIL`, `SMTP_PASS`, `SENDTO`, `RECAPTCHA_SECRET_KEY`.

## Docker image and deploy

- The `Dockerfile` copies source files by explicit name (`package.json server.js express.js`, `endpoints/`, `util/`). A new top-level file or directory needs a matching `COPY` line or the image will break at runtime even though `npm run start` works.
- The runtime stage deletes npm/npx/corepack and runs `apt-get upgrade` to cut CVEs; don't add runtime steps that need npm.
- `.github/workflows/image.yml` builds, smoke-tests, and Trivy-scans (CRITICAL/HIGH, unfixed ignored) on every PR and push; Trivy findings fail PRs but only warn on `main`/the weekly rebuild. Pushes to `main` publish `ghcr.io/corykim/node-contact-form:latest` plus a `sha-` tag.
- Merging to `main` is a production deploy: Watchtower on the server pulls `:latest` daily.

## Production server (www.cory.kim)

- Reachable over `ssh www.cory.kim`. The container `contact-form` is the `contact-form` service of the compose project in `/srv/app-data`: `compose.yaml` there `include`s `contact-form/docker-compose.yml`, which sets `PORT=8081` and binds `127.0.0.1:8081`. The same project runs unrelated services (e.g. `seerr`, `watchtower`), so always name the service.
- To deploy without waiting for Watchtower, after CI has pushed the image: `ssh www.cory.kim 'cd /srv/app-data && docker compose pull contact-form && docker compose up -d contact-form'`
- To confirm which commit is running: `ssh www.cory.kim 'docker inspect contact-form --format "{{index .Config.Labels \"org.opencontainers.image.revision\"}}"'`. On startup the logs should show `Server is ready to take our messages` (the SMTP check passed).
- nginx (`/etc/nginx/sites-available/corykim`) proxies only `location /send` to `127.0.0.1:8081` and sets `X-Forwarded-For $remote_addr`. Everything else on the site is a static resume served from `/srv/www`. For an end-to-end check, POST a bogus token to `https://www.cory.kim/send` and expect `400`. A real submission needs a valid reCAPTCHA token and sends an email.
- Actions are pinned to commit SHAs with a version comment; keep that format when bumping. Dependabot handles npm (minor/patch grouped), the Docker base image, and actions weekly.
