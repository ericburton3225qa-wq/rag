# Build stage: install dependencies with pip in a full Python image.
# Must match the distroless runtime: Debian 12 + Python 3.11.
FROM python:3.11-slim-bookworm AS build

WORKDIR /app

COPY requirements.txt .
RUN pip install --no-cache-dir --target=/deps -r requirements.txt

# Empty /app for the runtime stage, which has no shell to mkdir with.
# The app writes uploaded PDFs and the FAISS index here, so nonroot must own it.
RUN mkdir -p /rootfs/app

# Runtime stage: no shell, no package manager, runs as non-root (uid 65532).
FROM gcr.io/distroless/python3-debian12:nonroot

COPY --from=build --chown=65532:65532 /rootfs /
COPY --from=build /deps /deps

WORKDIR /app

# --chmod: build contexts sent from Windows arrive with read-only (555) dirs.
COPY --chown=65532:65532 --chmod=755 . .

# Streamlit assumes development mode when it isn't under site-packages,
# which then rejects --server.port.
ENV PYTHONPATH=/deps \
    PYTHONUNBUFFERED=1 \
    MALLOC_ARENA_MAX=2 \
    STREAMLIT_GLOBAL_DEVELOPMENT_MODE=false

EXPOSE 8501

ENTRYPOINT ["python3", "-m", "streamlit", "run", "streamlit_app.py", "--server.port=8501", "--server.address=0.0.0.0", "--server.fileWatcherType=none", "--browser.gatherUsageStats=false"]
