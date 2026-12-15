const IR_FINGER_THRESHOLD = 25000;

export function SensorMetricsBar({ ir, red, lastPacketAt, backendHealthy }) {
  const fingerDetected = ir > IR_FINGER_THRESHOLD;
  const formattedTime = lastPacketAt
    ? new Date(lastPacketAt).toLocaleTimeString()
    : '--';

  const apiLabel =
    backendHealthy === true
      ? 'Healthy (SQLite OK)'
      : backendHealthy === false
        ? 'Unreachable'
        : 'Checking...';

  return (
    <section className="metrics-bar" aria-label="Optical sensor telemetry">
      <div className="metric-item">
        <div className="metric-label">MAX30102 IR Raw</div>
        <div className="metric-val mono">{ir.toLocaleString()}</div>
      </div>

      <div className="metric-item">
        <div className="metric-label">MAX30102 Red Raw</div>
        <div className="metric-val mono">{red.toLocaleString()}</div>
      </div>

      <div className="metric-item">
        <div className="metric-label">Optical Finger Sensor</div>
        <div
          className="metric-val"
          style={{ color: fingerDetected ? '#56d364' : '#e3b341' }}
        >
          {fingerDetected ? 'Finger Detected' : 'No Finger / Idle'}
        </div>
      </div>

      <div className="metric-item">
        <div className="metric-label">Last Packet • Backend</div>
        <div className="metric-val mono" style={{ fontSize: '0.9rem' }}>
          {formattedTime} • {apiLabel}
        </div>
      </div>
    </section>
  );
}
