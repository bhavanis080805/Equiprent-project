# Equiprent-project

## Run locally with Docker

Requirements: Docker Engine with the Docker Compose plugin.

From the project directory, start the complete local stack:

```bash
docker compose up --build -d
```

- Website: http://localhost:8080
- Grafana: http://localhost:3000 (default login: `admin` / `admin`)

Grafana creates the `EquipRent` folder and `EquipRent - Local Overview` dashboard automatically. Prometheus stores request rate, request latency, server errors, and process metrics. Loki stores structured web-container logs, and Tempo stores HTTP request traces. Logs include trace and span IDs; open a log row's details and select `View Trace` to inspect its trace in Tempo. Browse the site to generate telemetry; allow about a minute for metrics and traces to appear.

Prometheus, Loki, Tempo, and the OpenTelemetry Collector are reachable inside the Docker network and are not published to the host. Alloy reads container logs through the local Docker socket. Set a different Grafana admin password before starting with `GRAFANA_ADMIN_PASSWORD=your-password docker compose up --build -d`. If host port 3000 is already in use, publish Grafana on another port, for example `GRAFANA_PORT=3001 docker compose up --build -d` (then open http://localhost:3001).

Stop the containers with `docker compose down`. To also delete the locally stored Grafana, Prometheus, Loki, Tempo, and Alloy data, use `docker compose down -v`.