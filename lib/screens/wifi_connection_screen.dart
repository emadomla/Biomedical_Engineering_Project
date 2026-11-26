import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../l10n/app_strings.dart';
import '../services/vital_monitor_controller.dart';

class WifiConnectionScreen extends StatefulWidget {
  const WifiConnectionScreen({super.key, required this.controller});

  final VitalMonitorController controller;

  @override
  State<WifiConnectionScreen> createState() => _WifiConnectionScreenState();
}

class _WifiConnectionScreenState extends State<WifiConnectionScreen> {
  late TextEditingController _portController;
  late TextEditingController _urlController;

  @override
  void initState() {
    super.initState();
    _portController = TextEditingController(
      text: widget.controller.serverPort.toString(),
    );
    _urlController = TextEditingController(
      text: widget.controller.externalUrl,
    );
  }

  @override
  void dispose() {
    _portController.dispose();
    _urlController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ctrl = widget.controller;
    final s = AppStrings(ctrl.isArabic);
    final serverUrl = ctrl.primaryServerUrl;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
      children: [
        _SectionCard(
          title: s.t('وضع الاتصال بالبيانات', 'Data Connection Mode'),
          child: Column(
            children: [
              RadioListTile<ConnectionSourceMode>(
                value: ConnectionSourceMode.localWifiServer,
                groupValue: ctrl.sourceMode,
                activeColor: const Color(0xFF00BFA5),
                title: Text(
                  s.t(
                    'استقبال مباشر من ESP32 عبر Wi-Fi (موصى به)',
                    'Direct ESP32 Wi-Fi Receiver (Recommended)',
                  ),
                  style: const TextStyle(color: Colors.white, fontSize: 14),
                ),
                subtitle: Text(
                  s.t(
                    'الهاتف يعمل كسيرفر محلي ويستقبل POST من ESP32',
                    'Phone runs an embedded HTTP server on /api/vitals',
                  ),
                  style: const TextStyle(
                    color: Color(0xFF8FA4C4),
                    fontSize: 12,
                  ),
                ),
                onChanged: (m) {
                  if (m != null) ctrl.setSourceMode(m);
                },
              ),
              RadioListTile<ConnectionSourceMode>(
                value: ConnectionSourceMode.externalUrlPolling,
                groupValue: ctrl.sourceMode,
                activeColor: const Color(0xFF00BFA5),
                title: Text(
                  s.t(
                    'قراءة من رابط سيرفر خارجي (GET)',
                    'Poll External Server URL (GET)',
                  ),
                  style: const TextStyle(color: Colors.white, fontSize: 14),
                ),
                subtitle: Text(
                  s.t(
                    'لو لديك سيرفر وسيط يستقبل البيانات وتريد قراءتها منه',
                    'If you have an intermediate server hosting latest JSON',
                  ),
                  style: const TextStyle(
                    color: Color(0xFF8FA4C4),
                    fontSize: 12,
                  ),
                ),
                onChanged: (m) {
                  if (m != null) ctrl.setSourceMode(m);
                },
              ),
              RadioListTile<ConnectionSourceMode>(
                value: ConnectionSourceMode.simulator,
                groupValue: ctrl.sourceMode,
                activeColor: const Color(0xFF00BFA5),
                title: Text(
                  s.t(
                    'محاكي تجريبي (Live Simulator)',
                    'Live Hardware Simulator',
                  ),
                  style: const TextStyle(color: Colors.white, fontSize: 14),
                ),
                subtitle: Text(
                  s.t(
                    'يولّد نبض وأكسجين وتخطيط قلب مطابق لكود الـ ESP32 للتجربة',
                    'Generates BPM, SpO2, and 100Hz ECG matching ESP32 JSON',
                  ),
                  style: const TextStyle(
                    color: Color(0xFF8FA4C4),
                    fontSize: 12,
                  ),
                ),
                onChanged: (m) {
                  if (m != null) ctrl.setSourceMode(m);
                },
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        if (ctrl.sourceMode == ConnectionSourceMode.localWifiServer)
          _SectionCard(
            title: s.t(
              'إعداد كود الـ ESP32 للربط بالهاتف',
              'ESP32 Wi-Fi Setup Instructions',
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  s.t(
                    '1. وصّل الهاتف والـ ESP32 بنفس شبكة الـ Wi-Fi (أو افتح Hotspot من الهاتف ووصل الـ ESP32 عليه).\n'
                    '2. انسخ الرابط التالي وضعه في متغير SERVER_URL داخل كود الـ ESP32:',
                    '1. Connect your phone & ESP32 to the same Wi-Fi (or phone Hotspot).\n'
                    '2. Copy this URL into SERVER_URL in your ESP32 code:',
                  ),
                  style: const TextStyle(
                    color: Color(0xFFB7C7DF),
                    fontSize: 13,
                    height: 1.5,
                  ),
                ),
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: const Color(0xFF08101C),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: const Color(0xFF00BFA5).withOpacity(0.5),
                    ),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: SelectableText(
                          serverUrl,
                          style: const TextStyle(
                            color: Color(0xFF64FFDA),
                            fontFamily: 'monospace',
                            fontSize: 13,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                      IconButton(
                        onPressed: () {
                          Clipboard.setData(ClipboardData(text: serverUrl));
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(
                                s.t('تم نسخ الرابط!', 'Copied URL!'),
                              ),
                            ),
                          );
                        },
                        icon: const Icon(
                          Icons.copy_rounded,
                          color: Color(0xFF64FFDA),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _portController,
                        keyboardType: TextInputType.number,
                        style: const TextStyle(color: Colors.white),
                        decoration: InputDecoration(
                          labelText: s.t('المنفذ (Port)', 'Port'),
                          filled: true,
                          fillColor: const Color(0xFF0B1320),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    FilledButton(
                      onPressed: () {
                        final p = int.tryParse(_portController.text.trim());
                        if (p != null && p >= 1024 && p <= 65535) {
                          ctrl.setServerPort(p);
                        }
                      },
                      child: Text(s.t('تطبيق', 'Apply')),
                    ),
                    const SizedBox(width: 8),
                    IconButton(
                      onPressed: ctrl.refreshNetworkIps,
                      icon: const Icon(Icons.refresh_rounded),
                      tooltip: s.t('تحديث IP', 'Refresh IP'),
                    ),
                  ],
                ),
                if (ctrl.localIps.length > 1) ...[
                  const SizedBox(height: 10),
                  Text(
                    '${s.t("عناوين الشبكة المتاحة:", "All detected IPs:")} ${ctrl.localIps.join(", ")}',
                    style: const TextStyle(
                      color: Color(0xFF8FA4C4),
                      fontSize: 11.5,
                    ),
                  ),
                ],
              ],
            ),
          ),
        if (ctrl.sourceMode == ConnectionSourceMode.externalUrlPolling)
          _SectionCard(
            title: s.t('رابط السيرفر الخارجي', 'External Server Endpoint'),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _urlController,
                    style: const TextStyle(color: Colors.white),
                    decoration: InputDecoration(
                      labelText: 'GET URL',
                      filled: true,
                      fillColor: const Color(0xFF0B1320),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                FilledButton(
                  onPressed: () => ctrl.setExternalUrl(_urlController.text),
                  child: Text(s.t('حفظ', 'Save')),
                ),
              ],
            ),
          ),
        if (ctrl.sourceMode == ConnectionSourceMode.simulator)
          _SectionCard(
            title: s.t('إعدادات المحاكي', 'Simulator Controls'),
            child: SwitchListTile(
              value: ctrl.simAbnormalMode,
              activeColor: const Color(0xFFFF5252),
              title: Text(
                s.t(
                  'محاكاة حالة خطر (نبض مرتفع + نقص أكسجين)',
                  'Simulate Abnormal Alert (High HR + Low SpO2)',
                ),
                style: const TextStyle(color: Colors.white, fontSize: 13.5),
              ),
              onChanged: ctrl.setSimulatorAbnormal,
            ),
          ),
        const SizedBox(height: 14),
        _SectionCard(
          title: s.t(
            'صيغة الـ JSON المتوافقة مع كود ESP32',
            'Expected ESP32 JSON Payload',
          ),
          child: const SelectableText(
            'POST /api/vitals\n'
            '{\n'
            '  "bpm": 76,\n'
            '  "spo2": null,   // or numeric %\n'
            '  "ir": 52100,\n'
            '  "red": 48300,\n'
            '  "ecg": [2048, 2060, ..., -1]\n'
            '}',
            style: TextStyle(
              color: Color(0xFF9FB3CE),
              fontFamily: 'monospace',
              fontSize: 12,
              height: 1.45,
            ),
          ),
        ),
      ],
    );
  }
}

class _SectionCard extends StatelessWidget {
  const _SectionCard({required this.title, required this.child});

  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFF111B2B),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFF22334D)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(
              color: Color(0xFF4DD0E1),
              fontSize: 14.5,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 10),
          child,
        ],
      ),
    );
  }
}
