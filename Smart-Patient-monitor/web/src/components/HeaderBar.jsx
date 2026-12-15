import { Activity, Settings } from 'lucide-react';

export function HeaderBar({
  deviceId,
  baseUrl,
  status,
  statusLabel,
  onOpenSettings,
}) {
  const endpointLabel = baseUrl ? baseUrl : 'Proxy -> https://localhost:8000';

  return (
    <header className="card header-bar">
      <div className="brand-group">
        <div className="brand-icon" aria-hidden="true">
          <Activity size={22} />
        </div>
        <div>
          <h1 className="brand-title">Smart Patient Monitor</h1>
          <div className="brand-subtitle">
            <span className="mono">{deviceId}</span>
            <span>•</span>
            <span className="mono">{endpointLabel}</span>
          </div>
        </div>
      </div>

      <div className="header-controls">
        <span className={`status-pill ${status}`}>
          <span className="status-dot" aria-hidden="true" />
          {statusLabel}
        </span>

        <button
          type="button"
          className="btn"
          onClick={onOpenSettings}
          title="Connection Settings"
        >
          <Settings size={15} />
          Settings
        </button>
      </div>
    </header>
  );
}
