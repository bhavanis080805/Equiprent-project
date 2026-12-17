require('./telemetry');

const path = require('node:path');
const express = require('express');
const client = require('prom-client');
const { context, trace } = require('@opentelemetry/api');

const app = express();
const metricsApp = express();
const registry = new client.Registry();
registry.setDefaultLabels({ service_name: 'equiprent-web' });
client.collectDefaultMetrics({ register: registry });

const requests = new client.Counter({
  name: 'http_server_requests_total',
  help: 'Total number of HTTP requests.',
  labelNames: ['method', 'path', 'status'],
  registers: [registry]
});

const requestDuration = new client.Histogram({
  name: 'http_server_request_duration_seconds',
  help: 'HTTP request duration in seconds.',
  labelNames: ['method', 'path', 'status'],
  buckets: [0.01, 0.05, 0.1, 0.25, 0.5, 1, 2.5, 5],
  registers: [registry]
});

app.disable('x-powered-by');
app.use((req, res, next) => {
  const start = process.hrtime.bigint();
  const span = trace.getSpan(context.active());
  const spanContext = span?.spanContext();

  res.on('finish', () => {
    const labels = {
      method: req.method,
      path: req.path,
      status: String(res.statusCode)
    };
    const durationMs = Number(process.hrtime.bigint() - start) / 1e6;
    requests.inc(labels);
    requestDuration.observe(labels, durationMs / 1000);
    console.log(JSON.stringify({
      timestamp: new Date().toISOString(),
      level: 'info',
      message: 'http_request',
      ...labels,
      duration_ms: Number(durationMs.toFixed(2)),
      trace_id: spanContext?.traceId,
      span_id: spanContext?.spanId
    }));
  });

  next();
});

app.get('/', (req, res) => res.sendFile(path.join(__dirname, 'index.html')));
app.get('/index.html', (req, res) => res.sendFile(path.join(__dirname, 'index.html')));
app.use('/css', express.static(path.join(__dirname, 'css')));
app.use('/js', express.static(path.join(__dirname, 'js')));
app.use('/data', express.static(path.join(__dirname, 'data')));
app.use('/assets', express.static(path.join(__dirname, 'assets')));
app.use((req, res) => res.sendStatus(404));

metricsApp.get('/metrics', async (req, res, next) => {
  try {
    res.set('Content-Type', registry.contentType);
    res.end(await registry.metrics());
  } catch (error) {
    next(error);
  }
});

app.listen(8080, '0.0.0.0');
metricsApp.listen(9464, '0.0.0.0');