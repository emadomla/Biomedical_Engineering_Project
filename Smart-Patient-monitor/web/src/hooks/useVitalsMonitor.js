import { useCallback, useEffect, useRef, useState } from 'react';
import {
  fetchBackendHealth,
  fetchLatestMeasurement,
  fetchMeasurementsHistory,
  fetchVitalsHistory,
} from '../services/vitalsApi';

export const MAX_ECG_SAMPLES = 250;
const POLL_INTERVAL_MS = 300;
const HISTORY_INTERVAL_MS = 5000;
const STALE_THRESHOLD_MS = 4000;
const STORAGE_KEY = 'spm_web_config_v1';
const DEFAULT_API_KEY = 'bme_secret_esp32_key_2026';

function loadInitialConfig() {
  try {
    const raw = localStorage.getItem(STORAGE_KEY);
    if (raw) {
      const parsed = JSON.parse(raw);
      return {
        baseUrl: typeof parsed.baseUrl === 'string' ? parsed.baseUrl : '',
        apiKey: typeof parsed.apiKey === 'string' && parsed.apiKey ? parsed.apiKey : DEFAULT_API_KEY,
      };
    }
  } catch {
    // Ignore storage access/parse errors
  }
  return { baseUrl: '', apiKey: DEFAULT_API_KEY };
}

export function useVitalsMonitor() {
  const [config, setConfig] = useState(loadInitialConfig);

  const [deviceId, setDeviceId] = useState('esp32-01');
  const [heartRateBpm, setHeartRateBpm] = useState(0);
  const [spo2Percent, setSpo2Percent] = useState(null);
  const [ir, setIr] = useState(0);
  const [red, setRed] = useState(0);
  const [leadsOff, setLeadsOff] = useState(false);
  const [status, setStatus] = useState('disconnected'); // 'online' | 'standby' | 'disconnected'
  const [lastError, setLastError] = useState(null);
  const [lastPacketAt, setLastPacketAt] = useState(null);
  const [ecgSamples, setEcgSamples] = useState([]);

  const [measurementsHistory, setMeasurementsHistory] = useState([]);
  const [vitalsHistory, setVitalsHistory] = useState([]);
  const [historyLoading, setHistoryLoading] = useState(false);
  const [backendHealthy, setBackendHealthy] = useState(null);

  const lastServerTsRef = useRef(null);
  const lastFreshAtRef = useRef(null);
  const inFlightRef = useRef(false);

  const applyTelemetryPayload = useCallback((data) => {
    if (!data || typeof data !== 'object') return;

    if (data.status === 'no_data') {
      setStatus('standby');
      setLastError(null);
      return;
    }

    const serverTs = typeof data.server_timestamp === 'string' ? data.server_timestamp : null;
    const isFreshPacket = serverTs !== null && serverTs !== lastServerTsRef.current;

    if (isFreshPacket) {
      const now = Date.now();
      lastServerTsRef.current = serverTs;
      lastFreshAtRef.current = now;
      setLastPacketAt(serverTs);

      if (Array.isArray(data.ecg)) {
        let foundLeadOff = false;
        const validSamples = [];

        for (const item of data.ecg) {
          if (typeof item === 'number' && Number.isFinite(item)) {
            if (item === -1) {
              foundLeadOff = true;
            } else {
              validSamples.push(item);
            }
          }
        }

        setLeadsOff(foundLeadOff);
        if (validSamples.length > 0) {
          setEcgSamples((prev) => {
            const merged = prev.concat(validSamples);
            return merged.length > MAX_ECG_SAMPLES
              ? merged.slice(merged.length - MAX_ECG_SAMPLES)
              : merged;
          });
        }
      }
    }

    if (typeof data.device_id === 'string' && data.device_id.trim()) {
      setDeviceId(data.device_id);
    }

    const nextBpm = typeof data.heart_rate_bpm === 'number' ? Math.round(data.heart_rate_bpm) : 0;
    const nextSpo2 = typeof data.spo2_percent === 'number' ? data.spo2_percent : null;
    setHeartRateBpm(nextBpm);
    setSpo2Percent(nextSpo2);
    setIr(typeof data.ir === 'number' ? Math.round(data.ir) : 0);
    setRed(typeof data.red === 'number' ? Math.round(data.red) : 0);

    const isStale =
      lastFreshAtRef.current === null || Date.now() - lastFreshAtRef.current > STALE_THRESHOLD_MS;

    if (nextBpm === 0 || isStale) {
      setStatus('standby');
    } else {
      setStatus('online');
    }
    setLastError(null);
  }, []);

  const refreshHistory = useCallback(async () => {
    setHistoryLoading(true);
    try {
      const [mRes, vRes, hRes] = await Promise.allSettled([
        fetchMeasurementsHistory({ baseUrl: config.baseUrl, apiKey: config.apiKey, limit: 25 }),
        fetchVitalsHistory({ baseUrl: config.baseUrl, apiKey: config.apiKey, limit: 25 }),
        fetchBackendHealth({ baseUrl: config.baseUrl }),
      ]);

      if (mRes.status === 'fulfilled' && Array.isArray(mRes.value?.data)) {
        setMeasurementsHistory(mRes.value.data);
      }
      if (vRes.status === 'fulfilled' && Array.isArray(vRes.value?.data)) {
        setVitalsHistory(vRes.value.data);
      }
      setBackendHealthy(hRes.status === 'fulfilled' && hRes.value?.status === 'ok');
    } finally {
      setHistoryLoading(false);
    }
  }, [config.apiKey, config.baseUrl]);

  useEffect(() => {
    const abortController = new AbortController();

    const pollLatest = async () => {
      if (inFlightRef.current || abortController.signal.aborted) return;
      inFlightRef.current = true;
      try {
        const data = await fetchLatestMeasurement({
          baseUrl: config.baseUrl,
          apiKey: config.apiKey,
          signal: abortController.signal,
        });
        if (!abortController.signal.aborted) {
          applyTelemetryPayload(data);
        }
      } catch (err) {
        if (abortController.signal.aborted) return;
        setStatus('disconnected');
        if (err?.status === 401) {
          setLastError('Unauthorized (401): Check X-API-Key in Settings.');
        } else {
          setLastError('Unable to reach backend server. Ensure FastAPI is running.');
        }
      } finally {
        inFlightRef.current = false;
      }
    };

    pollLatest();
    refreshHistory();

    const pollTimer = setInterval(pollLatest, POLL_INTERVAL_MS);
    const historyTimer = setInterval(refreshHistory, HISTORY_INTERVAL_MS);

    return () => {
      abortController.abort();
      clearInterval(pollTimer);
      clearInterval(historyTimer);
    };
  }, [applyTelemetryPayload, config.apiKey, config.baseUrl, refreshHistory]);

  const updateConfig = useCallback(({ baseUrl, apiKey }) => {
    const nextConfig = {
      baseUrl: (baseUrl ?? '').trim(),
      apiKey: (apiKey ?? '').trim() || DEFAULT_API_KEY,
    };
    setConfig(nextConfig);
    setLastError(null);
    lastServerTsRef.current = null;
    try {
      localStorage.setItem(STORAGE_KEY, JSON.stringify(nextConfig));
    } catch {
      // Ignore storage write errors
    }
  }, []);

  const clearEcgBuffer = useCallback(() => {
    setEcgSamples([]);
  }, []);

  const statusLabel =
    status === 'online'
      ? 'Online'
      : status === 'standby'
        ? 'Deep Sleep / Standby'
        : 'Disconnected';

  return {
    config,
    updateConfig,
    deviceId,
    heartRateBpm,
    spo2Percent,
    ir,
    red,
    leadsOff,
    status,
    statusLabel,
    lastError,
    lastPacketAt,
    ecgSamples,
    clearEcgBuffer,
    measurementsHistory,
    vitalsHistory,
    historyLoading,
    refreshHistory,
    backendHealthy,
  };
}
