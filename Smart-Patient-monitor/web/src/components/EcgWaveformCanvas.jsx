import { useEffect, useRef, useState } from 'react';
import { AlertTriangle, Trash2, ZoomIn } from 'lucide-react';
import { MAX_ECG_SAMPLES } from '../hooks/useVitalsMonitor';

export function EcgWaveformCanvas({ samples, leadsOff, status, onClear }) {
  const canvasRef = useRef(null);
  const [autoZoom, setAutoZoom] = useState(false);

  useEffect(() => {
    const canvas = canvasRef.current;
    if (!canvas) return undefined;

    const draw = () => {
      const rect = canvas.getBoundingClientRect();
      if (rect.width === 0 || rect.height === 0) return;

      const dpr = window.devicePixelRatio || 1;
      canvas.width = Math.round(rect.width * dpr);
      canvas.height = Math.round(rect.height * dpr);

      const ctx = canvas.getContext('2d');
      ctx.setTransform(dpr, 0, 0, dpr, 0, 0);

      const w = rect.width;
      const h = rect.height;

      // Clear background
      ctx.fillStyle = '#090d13';
      ctx.fillRect(0, 0, w, h);

      // Minor ECG grid (16px)
      ctx.strokeStyle = 'rgba(48, 54, 61, 0.35)';
      ctx.lineWidth = 1;
      ctx.beginPath();
      for (let x = 0; x <= w; x += 16) {
        ctx.moveTo(x + 0.5, 0);
        ctx.lineTo(x + 0.5, h);
      }
      for (let y = 0; y <= h; y += 16) {
        ctx.moveTo(0, y + 0.5);
        ctx.lineTo(w, y + 0.5);
      }
      ctx.stroke();

      // Major ECG grid (80px)
      ctx.strokeStyle = 'rgba(48, 54, 61, 0.75)';
      ctx.beginPath();
      for (let x = 0; x <= w; x += 80) {
        ctx.moveTo(x + 0.5, 0);
        ctx.lineTo(x + 0.5, h);
      }
      for (let y = 0; y <= h; y += 80) {
        ctx.moveTo(0, y + 0.5);
        ctx.lineTo(w, y + 0.5);
      }
      ctx.stroke();

      if (samples.length < 2) return;

      let minVal = 0;
      let maxVal = 4095;
      if (autoZoom) {
        let localMin = Infinity;
        let localMax = -Infinity;
        for (const s of samples) {
          if (s < localMin) localMin = s;
          if (s > localMax) localMax = s;
        }
        const pad = Math.max(80, (localMax - localMin) * 0.18);
        minVal = localMin - pad;
        maxVal = localMax + pad;
      }

      const range = Math.max(1, maxVal - minVal);
      const padY = 14;
      const plotH = h - padY * 2;
      const stepX = w / (MAX_ECG_SAMPLES - 1);
      const startX = (MAX_ECG_SAMPLES - samples.length) * stepX;

      // Subtle glow trace
      ctx.save();
      ctx.strokeStyle = '#00e5a3';
      ctx.lineWidth = 2.2;
      ctx.lineJoin = 'round';
      ctx.lineCap = 'round';
      ctx.shadowColor = 'rgba(0, 229, 163, 0.45)';
      ctx.shadowBlur = 8;

      ctx.beginPath();
      samples.forEach((value, index) => {
        const clamped = Math.min(maxVal, Math.max(minVal, value));
        const normalized = (clamped - minVal) / range;
        const x = startX + index * stepX;
        const y = padY + plotH * (1 - normalized);
        if (index === 0) {
          ctx.moveTo(x, y);
        } else {
          ctx.lineTo(x, y);
        }
      });
      ctx.stroke();
      ctx.restore();
    };

    draw();
    const observer = new ResizeObserver(draw);
    observer.observe(canvas);
    return () => observer.disconnect();
  }, [autoZoom, samples]);

  const overlayMessage =
    samples.length === 0
      ? status === 'standby'
        ? 'Device in Deep Sleep / Standby — waiting for active ECG samples...'
        : 'Waiting for ECG telemetry from ESP32...'
      : null;

  return (
    <section className="card ecg-card">
      <div className="ecg-header">
        <h2 className="section-label">Live ECG Waveform (100 Hz • 12-bit ADC)</h2>
        <div className="ecg-actions">
          <span className="mono">
            {samples.length} / {MAX_ECG_SAMPLES} pts
          </span>
          <button
            type="button"
            className={`btn ${autoZoom ? 'active' : ''}`}
            onClick={() => setAutoZoom((v) => !v)}
            title="Toggle between fixed 0-4095 ADC scale and auto-fit baseline zoom"
          >
            <ZoomIn size={14} />
            {autoZoom ? 'Auto Zoom' : '0–4095'}
          </button>
          <button
            type="button"
            className="btn"
            onClick={onClear}
            title="Clear ECG waveform buffer"
          >
            <Trash2 size={14} />
            Clear
          </button>
        </div>
      </div>

      {leadsOff && (
        <div className="leadoff-banner" role="alert">
          <AlertTriangle size={18} />
          <span>Electrodes Disconnected (Lead-Off)</span>
        </div>
      )}

      <div className="ecg-canvas-wrap">
        <canvas ref={canvasRef} className="ecg-canvas" />
        {overlayMessage && <div className="ecg-overlay">{overlayMessage}</div>}
      </div>
    </section>
  );
}
