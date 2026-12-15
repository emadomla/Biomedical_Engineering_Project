import { useState } from 'react';
import { Droplets, Heart, WifiOff } from 'lucide-react';
import { EcgWaveformCanvas } from './components/EcgWaveformCanvas';
import { HeaderBar } from './components/HeaderBar';
import { HistoryPanel } from './components/HistoryPanel';
import { SensorMetricsBar } from './components/SensorMetricsBar';
import { SettingsModal } from './components/SettingsModal';
import { VitalCard } from './components/VitalCard';
import { useVitalsMonitor } from './hooks/useVitalsMonitor';

function getHrBadge(bpm, status) {
  if (bpm === 0 || status !== 'online') return 'Standby';
  if (bpm < 60) return 'Low (< 60)';
  if (bpm > 100) return 'Elevated (> 100)';
  return 'Normal (60–100)';
}

function getSpo2Badge(spo2, status) {
  if (spo2 == null || spo2 === 0 || status !== 'online') return 'Standby';
  if (spo2 < 95) return 'Low (< 95%)';
  return 'Normal (95–100%)';
}

export default function App() {
  const monitor = useVitalsMonitor();
  const [settingsOpen, setSettingsOpen] = useState(false);

  const hrDisplay = monitor.heartRateBpm === 0 ? '--' : String(monitor.heartRateBpm);
  const spo2Display =
    monitor.spo2Percent == null || monitor.spo2Percent === 0
      ? '--'
      : monitor.spo2Percent.toFixed(1);

  return (
    <div className="app-shell">
      <HeaderBar
        deviceId={monitor.deviceId}
        baseUrl={monitor.config.baseUrl}
        status={monitor.status}
        statusLabel={monitor.statusLabel}
        onOpenSettings={() => setSettingsOpen(true)}
      />

      {monitor.lastError && monitor.status === 'disconnected' && (
        <div className="error-banner" role="alert">
          <WifiOff size={18} />
          <span>{monitor.lastError}</span>
        </div>
      )}

      <main className="monitor-grid">
        <EcgWaveformCanvas
          samples={monitor.ecgSamples}
          leadsOff={monitor.leadsOff}
          status={monitor.status}
          onClear={monitor.clearEcgBuffer}
        />

        <div className="vitals-column">
          <VitalCard
            title="Heart Rate"
            unit="BPM"
            valueDisplay={hrDisplay}
            accentColor="var(--heart)"
            icon={Heart}
            badgeText={getHrBadge(monitor.heartRateBpm, monitor.status)}
            footer={
              monitor.heartRateBpm === 0
                ? 'Finger removed or device in deep sleep'
                : 'MAX30102 rolling beat average'
            }
          />

          <VitalCard
            title="Blood Oxygen (SpO2)"
            unit="%"
            valueDisplay={spo2Display}
            accentColor="var(--spo2)"
            icon={Droplets}
            badgeText={getSpo2Badge(monitor.spo2Percent, monitor.status)}
            footer={
              monitor.spo2Percent == null || monitor.spo2Percent === 0
                ? 'Awaiting valid pulse oximetry signal'
                : 'MAX30102 Red / IR ratio'
            }
          />
        </div>
      </main>

      <SensorMetricsBar
        ir={monitor.ir}
        red={monitor.red}
        lastPacketAt={monitor.lastPacketAt}
        backendHealthy={monitor.backendHealthy}
      />

      <HistoryPanel
        measurements={monitor.measurementsHistory}
        vitals={monitor.vitalsHistory}
        loading={monitor.historyLoading}
        onRefresh={monitor.refreshHistory}
      />

      {settingsOpen && (
        <SettingsModal
          initialConfig={monitor.config}
          onSave={monitor.updateConfig}
          onClose={() => setSettingsOpen(false)}
        />
      )}
    </div>
  );
}
