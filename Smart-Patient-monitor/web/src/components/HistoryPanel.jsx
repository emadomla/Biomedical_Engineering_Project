import { useState } from 'react';
import { RefreshCw } from 'lucide-react';

function formatTimestamp(value) {
  if (!value) return '--';
  const d = new Date(value);
  return Number.isNaN(d.getTime()) ? String(value) : d.toLocaleString();
}

export function HistoryPanel({
  measurements,
  vitals,
  loading,
  onRefresh,
}) {
  const [activeTab, setActiveTab] = useState('measurements');
  const rows = activeTab === 'measurements' ? measurements : vitals;

  return (
    <section className="card">
      <div className="history-header">
        <div className="tab-group" role="tablist" aria-label="Telemetry history tables">
          <button
            type="button"
            role="tab"
            aria-selected={activeTab === 'measurements'}
            className={`btn ${activeTab === 'measurements' ? 'active' : ''}`}
            onClick={() => setActiveTab('measurements')}
          >
            Measurements ({measurements.length})
          </button>
          <button
            type="button"
            role="tab"
            aria-selected={activeTab === 'vitals'}
            className={`btn ${activeTab === 'vitals' ? 'active' : ''}`}
            onClick={() => setActiveTab('vitals')}
          >
            ESP32 Vitals ({vitals.length})
          </button>
        </div>

        <button
          type="button"
          className="btn"
          onClick={onRefresh}
          disabled={loading}
          title="Refresh SQLite history"
        >
          <RefreshCw size={14} />
          {loading ? 'Refreshing...' : 'Refresh'}
        </button>
      </div>

      <div className="table-scroll">
        <table className="data-table">
          <thead>
            {activeTab === 'measurements' ? (
              <tr>
                <th>ID</th>
                <th>Device</th>
                <th>Heart Rate</th>
                <th>SpO2</th>
                <th>Recorded At</th>
              </tr>
            ) : (
              <tr>
                <th>ID</th>
                <th>Device</th>
                <th>BPM</th>
                <th>SpO2</th>
                <th>IR / Red</th>
                <th>ECG Pts</th>
                <th>Recorded At</th>
              </tr>
            )}
          </thead>
          <tbody>
            {rows.length === 0 ? (
              <tr>
                <td className="empty-cell" colSpan={activeTab === 'measurements' ? 5 : 7}>
                  No persisted records yet.
                </td>
              </tr>
            ) : activeTab === 'measurements' ? (
              rows.map((row) => {
                const hrText = row.heart_rate_bpm === 0 ? '--' : `${row.heart_rate_bpm} BPM`;
                const spo2Text =
                  row.spo2_percent == null || row.spo2_percent === 0
                    ? '--'
                    : `${Number(row.spo2_percent).toFixed(1)}%`;
                return (
                  <tr key={row.id}>
                    <td className="mono">#{row.id}</td>
                    <td className="mono">{row.device_id}</td>
                    <td className="mono">{hrText}</td>
                    <td className="mono">{spo2Text}</td>
                    <td className="mono">{formatTimestamp(row.created_at)}</td>
                  </tr>
                );
              })
            ) : (
              rows.map((row) => {
                const bpmText = row.bpm === 0 ? '--' : `${row.bpm} BPM`;
                const spo2Text = row.spo2 == null || row.spo2 === 0 ? '--' : `${row.spo2}%`;
                const ecgCount = Array.isArray(row.ecg) ? row.ecg.length : 0;
                return (
                  <tr key={row.id}>
                    <td className="mono">#{row.id}</td>
                    <td className="mono">{row.device_id}</td>
                    <td className="mono">{bpmText}</td>
                    <td className="mono">{spo2Text}</td>
                    <td className="mono">
                      {row.ir} / {row.red}
                    </td>
                    <td className="mono">{ecgCount}</td>
                    <td className="mono">{formatTimestamp(row.created_at)}</td>
                  </tr>
                );
              })
            )}
          </tbody>
        </table>
      </div>
    </section>
  );
}
