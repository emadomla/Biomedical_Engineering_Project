class AppStrings {
  AppStrings(this.isAr);
  final bool isAr;

  String t(String ar, String en) => isAr ? ar : en;

  String get appTitle => 'VitalPulse Monitor';
  String get loginTitle => t('تسجيل الدخول الطبي', 'Medical Sign In');
  String get loginSubtitle => t(
        'أدخل اسمك لربط القياسات وسجل القراءات بحسابك',
        'Enter your name to save vital readings & history under your profile',
      );
  String get nameHint => t('الاسم الكامل (مثال: محمد أحمد)', 'Full Name');
  String get ageHint => t('العمر (اختياري)', 'Age (optional)');
  String get startMonitoring => t('ابدأ المتابعة', 'Start Monitoring');
  String get savedProfiles => t('الحسابات المسجلة', 'Saved Profiles');

  String get tabLive => t('المراقبة الحية', 'Live');
  String get tabHistory => t('السجل والرسوم', 'History');
  String get tabWifi => t('الربط والـ Wi-Fi', 'ESP32 Wi-Fi');
  String get tabGuide => t('الأجهزة والإرشادات', 'Sensors Guide');

  String get modeDigital => t('رقمي (Digital)', 'Digital');
  String get modeAnalog => t('مؤشرات (Analog)', 'Analog');
  String get modeBoth => t('الكل', 'Both');

  String get heartRate => t('معدل النبض', 'Heart Rate');
  String get spo2 => t('الأكسجين في الدم', 'Blood Oxygen');
  String get ecgTitle => t('رسم تخطيط القلب (ECG)', 'Live ECG Waveform');
  String get saveNow => t('حفظ القراءة الآن', 'Save Snapshot');
  String get snapshotSaved =>
      t('تم حفظ القراءة في السجل بنجاح', 'Snapshot saved to history');

  String get fingerDetected => t('الإصبع متصل (MAX30102)', 'Finger Detected');
  String get fingerMissing => t('ضع إصبعك على السنسور', 'Place Finger on Sensor');
  String get ecgConnected => t('أقطاب القلب متصلة', 'ECG Leads Connected');
  String get ecgLeadsOff =>
      t('أقطاب الـ ECG غير متصلة (LO+/LO-)', 'ECG Leads Off (LO+/LO-)');
  String get estimatedBadge => t('تقديري من Red/IR', 'Est. Red/IR');
  String get directBadge => t('قراءة مباشرة', 'Direct');
}
