const DEFAULT_TIMEOUT_MS = 3000;

/**
 * Resolves an API path against an optional base URL.
 * Empty baseUrl uses the same-origin Vite HTTPS proxy (/api, /health).
 */
export function buildUrl(baseUrl, path) {
  const normalizedPath = path.startsWith('/') ? path : `/${path}`;
  const trimmedBase = (baseUrl || '').trim().replace(/\/+$/, '');
  return trimmedBase ? `${trimmedBase}${normalizedPath}` : normalizedPath;
}

async function requestJson(url, { apiKey, signal, timeoutMs = DEFAULT_TIMEOUT_MS } = {}) {
  const controller = new AbortController();
  const timeoutId = setTimeout(() => controller.abort(), timeoutMs);

  const onParentAbort = () => controller.abort();
  if (signal) {
    if (signal.aborted) {
      controller.abort();
    } else {
      signal.addEventListener('abort', onParentAbort, { once: true });
    }
  }

  try {
    const headers = { Accept: 'application/json' };
    if (apiKey) {
      headers['X-API-Key'] = apiKey;
    }

    const response = await fetch(url, {
      method: 'GET',
      headers,
      signal: controller.signal,
    });

    if (!response.ok) {
      const error = new Error(`HTTP ${response.status}`);
      error.status = response.status;
      throw error;
    }

    return await response.json();
  } finally {
    clearTimeout(timeoutId);
    if (signal) {
      signal.removeEventListener('abort', onParentAbort);
    }
  }
}

export function fetchLatestMeasurement({ baseUrl, apiKey, signal }) {
  return requestJson(buildUrl(baseUrl, '/api/v1/measurements/latest'), {
    apiKey,
    signal,
  });
}

export function fetchMeasurementsHistory({ baseUrl, apiKey, limit = 25, signal }) {
  return requestJson(buildUrl(baseUrl, `/api/v1/measurements?limit=${limit}`), {
    apiKey,
    signal,
  });
}

export function fetchVitalsHistory({ baseUrl, apiKey, limit = 25, signal }) {
  return requestJson(buildUrl(baseUrl, `/api/vitals?limit=${limit}`), {
    apiKey,
    signal,
  });
}

export function fetchBackendHealth({ baseUrl, signal }) {
  return requestJson(buildUrl(baseUrl, '/health'), { signal });
}
