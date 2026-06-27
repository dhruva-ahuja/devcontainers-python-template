FROM python:3.13-slim AS builder
# Install uv
COPY --from=ghcr.io/astral-sh/uv:latest /uv /usr/local/bin/uv

WORKDIR /build
# Copy lockfile first for layer caching
COPY pyproject.toml uv.lock ./
RUN uv sync --frozen --no-dev --no-install-project --no-cache

# Copy application code
FROM python:3.13-slim
WORKDIR /app
# Copy only the virtual environment from the builder
COPY --from=builder /build/.venv /app/.venv
COPY app.py ./
# If you have application data in a local 'data' directory, uncomment the next line
COPY data/ ./data

# Ensure the module name matches your application (app.py -> app:app)
CMD [".venv/bin/python3", "-m", "uvicorn", "app:app", "--host", "0.0.0.0", "--port", "8000"]