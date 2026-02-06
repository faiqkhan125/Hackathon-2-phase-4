# Stage 1: Builder
FROM python:3.13-slim AS builder

WORKDIR /app

# Keep pip quiet and avoid writing pyc files
ENV PIP_NO_CACHE_DIR=1 PYTHONDONTWRITEBYTECODE=1

# Copy only requirements to leverage Docker cache
COPY requirements.txt .

# Install build deps only in builder, install Python deps to user site
RUN apt-get update \
    && apt-get install -y --no-install-recommends gcc build-essential libpq-dev \
    && python -m pip install --upgrade pip setuptools wheel \
    && python -m pip install --user -r requirements.txt \
    && apt-get purge -y --auto-remove gcc build-essential \
    && rm -rf /var/lib/apt/lists/*

# Stage 2: Runtime (minimal)
FROM python:3.13-slim

# Create unprivileged user
RUN useradd -m -u 1000 appuser

WORKDIR /app

# Copy installed packages from builder (user install) and app code
COPY --from=builder /root/.local /home/appuser/.local
COPY app/ ./app

# Ensure the local bin is on PATH and set safe env
ENV PATH=/home/appuser/.local/bin:$PATH PYTHONDONTWRITEBYTECODE=1 PIP_NO_CACHE_DIR=1

# Set ownership and switch to non-root user
RUN chown -R appuser:appuser /app /home/appuser/.local
USER appuser

# Expose port used by Uvicorn
EXPOSE 8000

# Lightweight healthcheck used by Kubernetes probes
HEALTHCHECK --interval=30s --timeout=3s --start-period=10s --retries=3 \
  CMD python -c "import urllib.request,sys;\
try:\
    urllib.request.urlopen('http://127.0.0.1:8000/health', timeout=2).read(); sys.exit(0)\
except Exception:\
    sys.exit(1)"

# Start the app
CMD ["uvicorn", "app.main:app", "--host", "0.0.0.0", "--port", "8000"]