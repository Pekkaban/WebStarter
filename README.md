# WebStarter

[![Build and test](https://github.com/Pekkaban/WebStarter/actions/workflows/ci.yml/badge.svg?branch=main)](https://github.com/Pekkaban/WebStarter/actions/workflows/ci.yml)

[Successful build, Kubernetes smoke test, and GHCR publish](https://github.com/Pekkaban/WebStarter/actions/runs/51956282665)

A small Django service that demonstrates a repeatable release from commit to Kubernetes. The container runs as a non-root user, applies database migrations on startup, and serves Django admin assets with WhiteNoise.

```text
commit -> Django tests -> Docker image -> kind smoke test -> GHCR
```

GitHub Actions builds the image on pull requests and pushes to `main`, loads it into a disposable kind cluster, and checks the home page, liveness, database readiness, and a static asset. A successful push to `main` publishes the same image to GHCR with the full commit SHA as its tag. The included GitLab pipeline runs the Django tests and publishes a SHA-tagged image on the default branch when the GitLab Container Registry is enabled. It uses rootless BuildKit.

## Run locally with Docker

Requires Docker and Python 3 on the host. Run these commands from the repository root.

```bash
docker build -t webstarter:local .
docker run --rm -p 127.0.0.1:8000:8000 \
  -e DJANGO_SECRET_KEY="$(python3 -c 'import secrets; print(secrets.token_urlsafe(48))')" \
  webstarter:local
```

Open [localhost:8000](http://localhost:8000). The development defaults allow requests to `localhost` and `127.0.0.1`. To use a custom domain, pass a comma-separated list of trusted hosts in `DJANGO_ALLOWED_HOSTS`.

## Deploy to Kubernetes with kind

Requires Docker, kind, kubectl, and Python 3. Use a free local port 8000. Stop the Docker container from the previous section if it is still running.

```bash
kind create cluster --name webstarter
docker build -t webstarter:local .
kind load docker-image webstarter:local --name webstarter

kubectl --context kind-webstarter create namespace webstarter
kubectl --context kind-webstarter -n webstarter create secret generic webstarter \
  --from-literal=django-secret-key="$(python3 -c 'import secrets; print(secrets.token_urlsafe(48))')"

kubectl config use-context kind-webstarter
./scripts/deploy.sh webstarter:local
kubectl -n webstarter port-forward svc/webstarter 8000:8000
```

In a second terminal:

```bash
curl --fail http://127.0.0.1:8000/
curl --fail http://127.0.0.1:8000/healthz
curl --fail http://127.0.0.1:8000/readyz
curl --fail -o /dev/null http://127.0.0.1:8000/static/admin/css/base.css
```

- `/` serves the project landing page.
- `/healthz` reports whether the Django process can respond.
- `/readyz` checks the database connection and returns `503` if it is unavailable.
- `/admin/` opens Django admin. To try it, create an account with `kubectl -n webstarter exec -it deploy/webstarter -- python manage.py createsuperuser`.

The deployment uses one replica and an SQLite database in an `emptyDir` volume. Records survive a container restart within the same pod and are cleared when Kubernetes replaces that pod. This keeps the demo self-contained. For data that must survive deployments, use persistent storage or a separate database.

### Deploy an image from CI

After a successful push, copy the full image reference from the GitHub Actions job summary or the GitLab build log. The cluster must have permission to pull it. For public access to GHCR, set the package visibility to public. On a private package, configure Kubernetes registry credentials before deploying. Use a cluster with a node architecture that matches the published image.

Create the namespace and application secret as above if this is a fresh cluster, then pass the published reference to the same deploy script:

```bash
./scripts/deploy.sh ghcr.io/pekkaban/webstarter:REPLACE_WITH_COMMIT_SHA
```

Replace `REPLACE_WITH_COMMIT_SHA` with the actual commit SHA before running the command.

### Diagnose a failed rollout

```bash
kubectl -n webstarter get pods,svc
kubectl -n webstarter describe deployment/webstarter
kubectl -n webstarter logs deployment/webstarter --tail=100
```

After deploying a second image tag, use `kubectl -n webstarter rollout undo deployment/webstarter` to return to the previous revision, and wait for it with `kubectl -n webstarter rollout status deployment/webstarter`. The previous image must still be available to the cluster.

Delete the local demo cluster with `kind delete cluster --name webstarter`.

## Run application checks without Docker

```bash
python3 -m venv .venv
source .venv/bin/activate
pip install -r requirements.txt
export DJANGO_SECRET_KEY="$(python3 -c 'import secrets; print(secrets.token_urlsafe(48))')"
python manage.py collectstatic --noinput
python manage.py check
python manage.py test
```
