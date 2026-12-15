export function VitalCard({ title, unit, valueDisplay, accentColor, icon: Icon, badgeText, footer }) {
  return (
    <article className="card vital-card">
      <div className="vital-top">
        <div className="vital-title-row">
          <Icon size={18} style={{ color: accentColor }} />
          <span>{title}</span>
        </div>
        <span className="vital-range-badge">{badgeText}</span>
      </div>

      <div className="vital-value-row">
        <span className="vital-value mono" style={{ color: accentColor }}>
          {valueDisplay}
        </span>
        <span className="vital-unit">{unit}</span>
      </div>

      <div className="vital-footer">{footer}</div>
    </article>
  );
}
