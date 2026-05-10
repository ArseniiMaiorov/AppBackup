FROM python:3.12-slim AS builder

RUN apt-get update && apt-get install -y --no-install-recommends \
    gdal-bin libgdal-dev libgeos-dev libproj-dev \
    && rm -rf /var/lib/apt/lists/*

WORKDIR /app

COPY requirements.txt .
RUN pip install --no-cache-dir -r requirements.txt

# ── production image ──────────────────────────────────────────────────────────
FROM python:3.12-slim AS runtime

RUN apt-get update && apt-get install -y --no-install-recommends \
    gdal-bin libgeos-c1v5 libproj25 \
    && rm -rf /var/lib/apt/lists/*

WORKDIR /app

# Копируем установленные пакеты из builder-слоя, без dev-заголовков
COPY --from=builder /usr/local/lib/python3.12 /usr/local/lib/python3.12
COPY --from=builder /usr/local/bin /usr/local/bin

COPY . .

RUN mkdir -p /app/cache/sentinel_scenes /app/debug/archives /app/.cache

EXPOSE 8000

CMD ["sh", "-c", "mkdir -p /app/cache/sentinel_scenes /app/debug/archives /app/.cache && exec uvicorn main:app --host 0.0.0.0 --port 8000"]
