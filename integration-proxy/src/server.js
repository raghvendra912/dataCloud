import express from 'express';
import helmet from 'helmet';
import morgan from 'morgan';
import cors from 'cors';
import dotenv from 'dotenv';
import axios from 'axios';
import { v4 as uuidv4 } from 'uuid';
import fs from 'fs';
import path from 'path';
import { fileURLToPath } from 'url';

// Init env
dotenv.config();

// Resolve __dirname for ES modules
const __filename = fileURLToPath(import.meta.url);
const __dirname = path.dirname(__filename);

// Config
const PORT = process.env.PORT || 3000;
const API_KEY = process.env.API_KEY;
const LOG_LEVEL = process.env.LOG_LEVEL || 'info';

// Basic validation of API key on startup
if (!API_KEY) {
  // Do not throw in free host environments; log warning but still start
  console.error('WARNING: API_KEY is not set. Requests will fail auth.');
}

// Storage paths
const DATA_DIR = path.resolve(__dirname, '../data');
const RESPONSES_FILE = path.join(DATA_DIR, 'responses.json');

// Ensure data dir and file exist
function ensureStorage() {
  if (!fs.existsSync(DATA_DIR)) {
    fs.mkdirSync(DATA_DIR, { recursive: true });
  }
  if (!fs.existsSync(RESPONSES_FILE)) {
    fs.writeFileSync(RESPONSES_FILE, JSON.stringify({ responses: [] }, null, 2), 'utf-8');
  }
}

function readStore() {
  ensureStorage();
  try {
    const raw = fs.readFileSync(RESPONSES_FILE, 'utf-8');
    return JSON.parse(raw);
  } catch (e) {
    console.error('Failed to read store:', e);
    return { responses: [] };
  }
}

function writeStore(store) {
  ensureStorage();
  fs.writeFileSync(RESPONSES_FILE, JSON.stringify(store, null, 2), 'utf-8');
}

// App
const app = express();
app.use(helmet());
app.use(express.json({ limit: '1mb' }));
app.use(express.urlencoded({ extended: false }));
app.disable('x-powered-by');

// CORS disabled by default; enable if you need browser clients
app.use(cors({ origin: false }));

// Logging
if (LOG_LEVEL !== 'error') {
  app.use(morgan('combined'));
}

// Simple auth middleware
function requireApiKey(req, res, next) {
  const key = req.header('X-API-Key');
  if (!API_KEY) {
    return res.status(500).json({ error: 'Server not configured with API key' });
  }
  if (!key || key !== API_KEY) {
    return res.status(401).json({ error: 'Unauthorized' });
  }
  next();
}

// Health
app.get('/health', (req, res) => {
  res.json({ status: 'ok' });
});

// Get stored response by id
app.get('/responses/:id', requireApiKey, (req, res) => {
  const { id } = req.params;
  const store = readStore();
  const record = store.responses.find(r => r.id === id);
  if (!record) {
    return res.status(404).json({ error: 'Not found' });
  }
  res.json(record);
});

// Proxy POST: accepts targetUrl, payload, correlationKey
app.post('/proxy', requireApiKey, async (req, res) => {
  const { targetUrl, payload, correlationKey } = req.body || {};
  if (!targetUrl || typeof targetUrl !== 'string') {
    return res.status(400).json({ error: 'targetUrl is required (string)' });
  }

  const id = uuidv4();
  const startedAt = new Date().toISOString();

  let responseStatus = null;
  let responseBody = null;
  let responseHeaders = null;
  let errorMessage = null;

  try {
    const resp = await axios.post(targetUrl, payload ?? {}, {
      headers: {
        'Content-Type': 'application/json'
      },
      timeout: 30000
    });

    responseStatus = resp.status;
    responseHeaders = resp.headers;

    // Try to keep body as JSON if possible
    responseBody = resp.data;
  } catch (err) {
    if (err.response) {
      responseStatus = err.response.status;
      responseHeaders = err.response.headers;
      responseBody = err.response.data;
      errorMessage = `Upstream error status ${responseStatus}`;
    } else if (err.request) {
      errorMessage = 'No response received from target';
    } else {
      errorMessage = err.message || 'Unknown error';
    }
  }

  const finishedAt = new Date().toISOString();

  // Normalize record
  const record = {
    id,
    startedAt,
    finishedAt,
    correlationKey: correlationKey || null,
    targetUrl,
    requestPayload: payload ?? {},
    responseStatus,
    responseHeaders,
    responseBody,
    errorMessage
  };

  // Persist
  const store = readStore();
  store.responses.unshift(record);
  // Cap the in-file history to prevent unbounded growth on free tiers
  if (store.responses.length > 1000) {
    store.responses = store.responses.slice(0, 1000);
  }
  writeStore(store);

  // Return normalized output
  const result = {
    id,
    responseStatus,
    responseBody
  };

  if (errorMessage && !responseStatus) {
    return res.status(502).json({ ...result, error: errorMessage });
  }
  res.status(responseStatus || 200).json(result);
});

// Root
app.get('/', (req, res) => {
  res.json({
    name: 'integration-proxy',
    version: '1.0.0',
    endpoints: ['/health', '/proxy', '/responses/:id']
  });
});

// Start
app.listen(PORT, () => {
  console.log(`integration-proxy listening on port ${PORT}`);
});
