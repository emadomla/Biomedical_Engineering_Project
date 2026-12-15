import { useState } from 'react';
import { Eye, EyeOff } from 'lucide-react';

export function SettingsModal({ initialConfig, onSave, onClose }) {
  const [baseUrl, setBaseUrl] = useState(initialConfig.baseUrl);
  const [apiKey, setApiKey] = useState(initialConfig.apiKey);
  const [showKey, setShowKey] = useState(false);

  const handleSubmit = (e) => {
    e.preventDefault();
    onSave({ baseUrl, apiKey });
    onClose();
  };

  return (
    <div className="modal-backdrop" role="dialog" aria-modal="true" aria-labelledby="settings-title">
      <form className="modal-card" onSubmit={handleSubmit}>
        <h2 id="settings-title" className="modal-title">
          Backend Connection Settings
        </h2>

        <div className="form-field">
          <label htmlFor="backend-url">Backend Base URL</label>
          <input
            id="backend-url"
            type="text"
            className="text-input mono"
            placeholder="(empty = Vite HTTPS proxy -> localhost:8000)"
            value={baseUrl}
            onChange={(e) => setBaseUrl(e.target.value)}
          />
          <span className="field-hint">
            Leave empty for local Vite dev proxy, or enter e.g. https://192.168.1.100:8000.
          </span>
        </div>

        <div className="form-field">
          <label htmlFor="api-key">X-API-Key</label>
          <div className="input-row">
            <input
              id="api-key"
              type={showKey ? 'text' : 'password'}
              className="text-input mono"
              value={apiKey}
              onChange={(e) => setApiKey(e.target.value)}
              required
            />
            <button
              type="button"
              className="btn"
              onClick={() => setShowKey((v) => !v)}
              aria-label={showKey ? 'Hide API key' : 'Show API key'}
            >
              {showKey ? <EyeOff size={15} /> : <Eye size={15} />}
            </button>
          </div>
          <span className="field-hint">
            Must match ESP32_API_KEY in backend/.env.
          </span>
        </div>

        <div className="modal-actions">
          <button type="button" className="btn" onClick={onClose}>
            Cancel
          </button>
          <button type="submit" className="btn primary">
            Save Settings
          </button>
        </div>
      </form>
    </div>
  );
}
