import 'package:flutter/material.dart';
import '../l10n/app_strings.dart';
import '../services/vital_monitor_controller.dart';

class SensorsGuideScreen extends StatelessWidget {
  const SensorsGuideScreen({super.key, required this.controller});

  final VitalMonitorController controller;

  @override
  Widget build(BuildContext context) {
    final s = AppStrings(controller.isArabic);
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
      children: [
        _GuideCard(
          icon: Icons.memory_rounded,
          accent: const Color(0xFF4DD0E1),
          title: s.t('توصيلات وحدة ESP32', 'ESP32 Pinout & Power'),
          bullets: [
            s.t(
              'واجهة I2C لحساس MAX30102: SDA = GPIO 21 ، SCL = GPIO 22',
              'MAX30102 I2C: SDA = GPIO 21, SCL = GPIO 22',
            ),
            s.t(
              'مقاطعة الاستيقاظ (Wakeup): WAKE_PIN = GPIO 27 (يعمل على إيقاظ الـ ESP32 من السكون العميق عند لمس الحساس)',
              'Wakeup Interrupt: WAKE_PIN = GPIO 27 (wakes ESP32 from Deep Sleep on finger proximity)',
            ),
            s.t(
              'توصيل حساس تخطيط القلب ECG: ECG_PIN = GPIO 34 (ADC 12-bit) ، LO+ = GPIO 32 ، LO- = GPIO 33',
              'ECG Sensor: ECG_PIN = GPIO 34 (12-bit ADC), LO+ = GPIO 32, LO- = GPIO 33',
            ),
            s.t(
              'توفير الطاقة: ينطفئ الـ Wi-Fi بعد 5 ثوانٍ من غياب الإشارة، ويدخل في Deep Sleep بعد 120 ثانية.',
              'Power Saving: Wi-Fi turns off after 5s idle; Deep Sleep starts after 120s.',
            ),
          ],
        ),
        const SizedBox(height: 12),
        _GuideCard(
          icon: Icons.fingerprint_rounded,
          accent: const Color(0xFFFF6B81),
          title: s.t(
            'حساس MAX30102 (النبض والأكسجين SpO2)',
            'MAX30102 Pulse & SpO2 Sensor',
          ),
          bullets: [
            s.t(
              'يعتمد الكود على عتبة IR > 25,000 لاكتشاف وجود الإصبع وحساب متوسط النبض (40–200 BPM).',
              'Firmware detects finger when IR > 25,000 and averages valid beats (40–200 BPM).',
            ),
            s.t(
              'ملاحظة تقنية: كود الـ ESP32 يرسل حالياً "spo2": null مع إرسال قيمتي IR و Red الخام؛ يقوم التطبيق تلقائياً بتقدير SpO2 من نسبة Red/IR (أو قراءتها مباشرة إذا أضفت الحساب على الـ ESP32).',
              'Technical note: Your ESP32 currently sends "spo2": null with raw IR & Red; the app estimates SpO2 via Red/IR ratio or displays direct firmware SpO2 if added.',
            ),
            s.t(
              'لأدق قراءة: ضع الإصبع بثبات دون ضغط زائد لتجنب تشويه تدفق الدم.',
              'Best accuracy: rest your fingertip steadily without pressing too hard.',
            ),
          ],
        ),
        const SizedBox(height: 12),
        _GuideCard(
          icon: Icons.monitor_heart_outlined,
          accent: const Color(0xFF00E676),
          title: s.t('حساس تخطيط القلب ECG (AD8232)', 'ECG Sensor (AD8232)'),
          bullets: [
            s.t(
              'يقوم الـ ESP32 بأخذ 25 عينة كل 250 مللي ثانية (بمعدل 100 Hz) وإرسالها للرسم الفوري.',
              'ESP32 samples every 10ms (100 Hz) and sends 25-sample batches every 250ms.',
            ),
            s.t(
              'عند انفصال الأقطاب (LO+ أو LO- = HIGH)، يرسل الكود القيمة -1 فيعرض التطبيق تحذير فصل الأقطاب.',
              'If LO+ or LO- goes HIGH, firmware sends -1 and the app flags Leads Off.',
            ),
            s.t(
              'تثبيت الأقطاب القياسي: الأحمر (RA يمين الصدر)، الأصفر (LA يسار الصدر)، الأخضر (RL أسفل البطن يمين).',
              'Standard lead placement: RA (right chest), LA (left chest), RL (lower right abdomen).',
            ),
          ],
        ),
        const SizedBox(height: 12),
        _GuideCard(
          icon: Icons.health_and_safety_outlined,
          accent: const Color(0xFFFFB74D),
          title: s.t('المعدلات الطبيعية وإخلاء المسؤولية', 'Normal Ranges & Disclaimer'),
          bullets: [
            s.t(
              'معدل نبض القلب الطبيعي أثناء الراحة للبالغين: 60 – 100 BPM.',
              'Normal resting adult Heart Rate: 60 – 100 BPM.',
            ),
            s.t(
              'نسبة الأكسجين الطبيعية في الدم (SpO2): 95% – 100%.',
              'Normal Blood Oxygen (SpO2): 95% – 100%.',
            ),
            s.t(
              'تنبيه طبي: هذا التطبيق أداة مساعدة تعليمية ومراقبة أولية ولا يُغني عن الأجهزة الطبية المعتمدة أو استشارة الطبيب.',
              'Medical Disclaimer: This app is for educational/monitoring assistance and is not a certified medical diagnostic device.',
            ),
          ],
        ),
      ],
    );
  }
}

class _GuideCard extends StatelessWidget {
  const _GuideCard({
    required this.icon,
    required this.accent,
    required this.title,
    required this.bullets,
  });

  final IconData icon;
  final Color accent;
  final String title;
  final List<String> bullets;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFF111B2B),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: accent.withOpacity(0.32)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, color: accent, size: 22),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  title,
                  style: TextStyle(
                    color: accent,
                    fontSize: 15,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          for (final item in bullets)
            Padding(
              padding: const EdgeInsets.only(bottom: 7),
              child: Text(
                '• $item',
                style: const TextStyle(
                  color: Color(0xFFD0DCEB),
                  fontSize: 12.8,
                  height: 1.45,
                ),
              ),
            ),
        ],
      ),
    );
  }
}
