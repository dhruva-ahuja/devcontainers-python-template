# FastAPI + Dev Containers + uv: Docker Compose Workflow

A reference project showing how to set up VS Code Dev Containers for Python projects using **uv** as the package manager and **FastAPI** as the example framework. This version uses **Docker Compose** for both app runtime and devcontainer startup.

## Why Dev Containers + uv?

- **Reproducible environments** -- every developer gets the same OS, Python version, and dependencies regardless of their host machine.
- **Fast dependency management** -- uv resolves and installs packages in seconds, with a deterministic lockfile (`uv.lock`).
- **Native VS Code debugging** -- set breakpoints and step through FastAPI code with zero extra setup.
- **Clean host machine** -- no global Python installs, no virtualenv clutter.

## Prerequisites

- [Docker Desktop](https://www.docker.com/products/docker-desktop/) (or any Docker-compatible runtime)
- [VS Code](https://code.visualstudio.com/) with the [Dev Containers extension](https://marketplace.visualstudio.com/items?itemName=ms-vscode-remote.remote-containers)

## Quick Start

1. Clone the repo:
   ```bash
   git clone <repo-url>
  cd fastapi_practice
   ```

2. Open in VS Code and reopen in the Dev Container:
   - Open the Command Palette (`Cmd+Shift+P` / `Ctrl+Shift+P`)
   - Select **Dev Containers: Reopen in Container**
  - VS Code starts the `app` service from `docker-compose.yml` + `docker-compose.dev.yml`
  - Wait for the container to build and dependencies to install

3. Run the app:
   ```bash
   uv run uvicorn app:app --host 0.0.0.0 --port 8000 --reload
   ```

4. Open `http://localhost:8000` in your browser.

## Project Structure

```
.
├── .devcontainer/
│   └── devcontainer.json    # Dev Container configuration
├── .vscode/
│   └── launch.json          # Debug configuration
├── data/
│   └── cache.py             # Sample data module
├── app.py                   # FastAPI application
├── Dockerfile               # Multi-stage build (builder + production)
├── docker-compose.yml       # Base compose file (build + ports)
├── docker-compose.dev.yml   # Dev override (builder target + bind mount + sleep)
├── pyproject.toml           # Project metadata and dependencies (uv)
├── uv.lock                  # Locked dependency versions
├── .python-version          # Python version pin (3.13)
└── .dockerignore
```

## How It Works

### The Dockerfile (Multi-Stage Build)

The Dockerfile uses two stages:

```dockerfile
# Stage 1: builder -- installs dependencies with uv
FROM python:3.13-slim AS builder
COPY --from=ghcr.io/astral-sh/uv:latest /uv /usr/local/bin/uv
WORKDIR /build
COPY pyproject.toml uv.lock ./
RUN uv sync --frozen --no-dev --no-install-project --no-cache

# Stage 2: production -- copies only the venv and app code
FROM python:3.13-slim
WORKDIR /app
COPY --from=builder /build/.venv /app/.venv
COPY app.py ./
COPY data/ ./data
CMD [".venv/bin/python3", "-m", "uvicorn", "app:app", "--host", "0.0.0.0", "--port", "8000"]
```

**Key decisions:**
- `COPY --from=ghcr.io/astral-sh/uv:latest` pulls uv from its official image -- no install scripts needed.
- Lockfile is copied before app code so dependency layers are cached across builds.
- Production stage has no uv and no dev dependencies, keeping the image small.

### Docker Compose Files

The project uses two compose files layered together:

```yaml
# docker-compose.yml (base)
services:
  app:
    build:
      context: .
      dockerfile: Dockerfile
    ports:
      - "8000:8000"
```

```yaml
# docker-compose.dev.yml (development override)
services:
  app:
    build:
      target: builder
    volumes:
      - .:/build
    command: sleep infinity
```

Why this split works well:
- `docker-compose.yml` defines the default app image build and exposed port.
- `docker-compose.dev.yml` switches to the `builder` stage, mounts your source for live edits, and keeps the container running for VS Code attach/debug.

### The Dev Container

The devcontainer uses Docker Compose and attaches to the `app` service:

```jsonc
// .devcontainer/devcontainer.json
{
  "dockerComposeFile": [
    "../docker-compose.yml",
    "../docker-compose.dev.yml"
  ],
  "service": "app",
  "customizations": {
    "vscode": {
      "extensions": ["ms-python.python", "ms-python.debugpy"],
      "settings": {
        "python.defaultInterpreterPath": "/build/.venv/bin/python3"
      }
    }
  },
  "containerEnv": {
    // Add environment variables here if needed
  },
  "forwardPorts": [8000],
  "workspaceFolder": "/build",
  "postCreateCommand": "uv sync --frozen"
}
```

**What this gives you:**
- VS Code automatically installs the Python and debugpy extensions.
- The Python interpreter points to the venv created by uv.
- Port 8000 is forwarded to your host machine.
- The workspace inside the container is `/build`, matching the bind mount from `docker-compose.dev.yml`.
- `postCreateCommand` runs `uv sync --frozen` after the container is created.

### Debugging

The included [launch.json](.vscode/launch.json) lets you press **F5** to start debugging:

```jsonc
{
  "name": "(devcontainer) Debug FastAPI",
  "type": "debugpy",
  "request": "launch",
  "module": "uvicorn",
  "args": ["app:app", "--host", "0.0.0.0", "--port", "8000", "--reload"]
}
```

This launches uvicorn through debugpy, so breakpoints in `app.py` (or any module) work out of the box. The `debugpy` package is listed as a dev dependency in `pyproject.toml` and is installed by `uv sync` in the dev container.

## Managing Dependencies

All dependency management happens inside the dev container using uv:

```bash
# Add a package
uv add httpx

# Add a dev-only package
uv add --group dev pytest

# Sync dependencies from lockfile
uv sync --frozen

# Run a command through the venv
uv run python -c "import fastapi; print(fastapi.__version__)"
```

The `uv.lock` file is committed to the repo so that every developer and CI build uses identical versions.

## Running in Production

Build and run the production image (uses the final Dockerfile stage, not the builder):

```bash
docker build -t fastapi-app .
docker run -p 8000:8000 fastapi-app
```

The production image contains only the Python runtime, the venv, and your application code -- no uv, no dev dependencies, no build tools.

## Adapting This for Your Project

1. **Different framework?** Replace `fastapi` and `uvicorn` in `pyproject.toml` with your framework. Update the `CMD` in the Dockerfile and the `module`/`args` in `launch.json` accordingly.

2. **Different Python version?** Change the base image in the Dockerfile (`python:3.13-slim` -> `python:3.12-slim`) and update `.python-version`.

3. **Additional VS Code extensions?** Add extension IDs to the `extensions` array in `devcontainer.json`.

4. **Environment variables?** Add a `"containerEnv"` section to `devcontainer.json`:
   ```jsonc
   "containerEnv": {
     "DATABASE_URL": "postgresql://localhost:5432/mydb"
   }
   ```

5. **Additional services (database, Redis)?** Add them to `docker-compose.yml` (or another override file), then include that file in `dockerComposeFile` and connect via service name from your app.

## Template: Devcontainer + Docker Compose

Use this template when your project already has Docker Compose and you want a devcontainer setup with debugging support.

### 1) Base compose file

```yaml
services:
  app:
    build:
      context: .
      dockerfile: Dockerfile
    ports:
      - "8000:8000"
```

### 2) Development override compose file

```yaml
services:
  app:
    build:
      target: builder
    volumes:
      - .:/workspace
    command: sleep infinity
```

### 3) Devcontainer configuration

```jsonc
{
  "name": "Python Dev Container",
  "dockerComposeFile": [
    "../docker-compose.yml",
    "../docker-compose.dev.yml"
  ],
  "service": "app",
  "workspaceFolder": "/workspace",
  "customizations": {
    "vscode": {
      "extensions": [
        "ms-python.python",
        "ms-python.debugpy"
      ],
      "settings": {
        "python.defaultInterpreterPath": "/workspace/.venv/bin/python3"
      }
    }
  },
  "forwardPorts": [8000],
  "postCreateCommand": "uv sync --frozen"
}
```

### 4) Debug launch configuration

```jsonc
{
  "version": "0.2.0",
  "configurations": [
    {
      "name": "(devcontainer) Debug App",
      "type": "debugpy",
      "request": "launch",
      "module": "uvicorn",
      "args": ["app:app", "--host", "0.0.0.0", "--port", "8000", "--reload"]
    }
  ]
}
```

## API Endpoints

| Method | Path              | Description         |
|--------|-------------------|---------------------|
| GET    | `/`               | Returns hello world |
| GET    | `/items/{item_id}`| Looks up an item    |

## License

MIT
