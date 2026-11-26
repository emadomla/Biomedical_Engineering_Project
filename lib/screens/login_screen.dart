import 'package:flutter/material.dart';
import '../l10n/app_strings.dart';
import '../models/user_profile.dart';
import '../services/auth_service.dart';
import '../services/vital_monitor_controller.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key, required this.controller});

  final VitalMonitorController controller;

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _ageController = TextEditingController();
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  List<UserProfile> _savedProfiles = <UserProfile>[];
  bool _isSubmitting = false;

  @override
  void initState() {
    super.initState();
    _loadProfiles();
  }

  Future<void> _loadProfiles() async {
    final list = await AuthService.instance.getSavedProfiles();
    if (!mounted) return;
    setState(() => _savedProfiles = list);
  }

  Future<void> _submitName(String name, {int? age}) async {
    if (_isSubmitting) return;
    setState(() => _isSubmitting = true);
    try {
      await widget.controller.login(name, age: age);
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _ageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = AppStrings(widget.controller.isArabic);
    return Scaffold(
      backgroundColor: const Color(0xFF0A111D),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 20),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Align(
                    alignment: AlignmentDirectional.centerEnd,
                    child: TextButton.icon(
                      onPressed: widget.controller.toggleLocale,
                      icon: const Icon(Icons.language, size: 18),
                      label: Text(widget.controller.isArabic ? 'EN' : 'عربي'),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Center(
                    child: Container(
                      width: 82,
                      height: 82,
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          colors: [Color(0xFF00BFA5), Color(0xFF00838F)],
                        ),
                        borderRadius: BorderRadius.circular(24),
                        boxShadow: [
                          BoxShadow(
                            color: const Color(0xFF00BFA5).withOpacity(0.32),
                            blurRadius: 22,
                            offset: const Offset(0, 8),
                          ),
                        ],
                      ),
                      child: const Icon(
                        Icons.monitor_heart_rounded,
                        color: Colors.white,
                        size: 46,
                      ),
                    ),
                  ),
                  const SizedBox(height: 18),
                  Text(
                    s.appTitle,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 26,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    s.loginTitle,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: Color(0xFF4DD0E1),
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    s.loginSubtitle,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: Color(0xFF90A4C0),
                      fontSize: 13.5,
                      height: 1.45,
                    ),
                  ),
                  const SizedBox(height: 24),
                  Container(
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      color: const Color(0xFF111B2B),
                      borderRadius: BorderRadius.circular(22),
                      border: Border.all(color: const Color(0xFF21324B)),
                    ),
                    child: Form(
                      key: _formKey,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          TextFormField(
                            controller: _nameController,
                            textInputAction: TextInputAction.next,
                            style: const TextStyle(color: Colors.white),
                            decoration: InputDecoration(
                              labelText: s.nameHint,
                              prefixIcon: const Icon(Icons.person_outline),
                              filled: true,
                              fillColor: const Color(0xFF0B1320),
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(14),
                              ),
                            ),
                            validator: (val) {
                              if (val == null || val.trim().isEmpty) {
                                return s.t(
                                  'يرجى إدخال اسم المستخدم',
                                  'Please enter your name',
                                );
                              }
                              return null;
                            },
                          ),
                          const SizedBox(height: 14),
                          TextFormField(
                            controller: _ageController,
                            keyboardType: TextInputType.number,
                            style: const TextStyle(color: Colors.white),
                            decoration: InputDecoration(
                              labelText: s.ageHint,
                              prefixIcon: const Icon(Icons.cake_outlined),
                              filled: true,
                              fillColor: const Color(0xFF0B1320),
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(14),
                              ),
                            ),
                          ),
                          const SizedBox(height: 18),
                          FilledButton.icon(
                            onPressed: _isSubmitting
                                ? null
                                : () {
                                    if (!_formKey.currentState!.validate()) {
                                      return;
                                    }
                                    final age = int.tryParse(
                                      _ageController.text.trim(),
                                    );
                                    _submitName(
                                      _nameController.text.trim(),
                                      age: age,
                                    );
                                  },
                            style: FilledButton.styleFrom(
                              backgroundColor: const Color(0xFF00BFA5),
                              foregroundColor: const Color(0xFF04221F),
                              padding: const EdgeInsets.symmetric(vertical: 15),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14),
                              ),
                            ),
                            icon: _isSubmitting
                                ? const SizedBox(
                                    width: 18,
                                    height: 18,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                    ),
                                  )
                                : const Icon(Icons.login_rounded),
                            label: Text(
                              s.startMonitoring,
                              style: const TextStyle(
                                fontSize: 15.5,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  if (_savedProfiles.isNotEmpty) ...[
                    const SizedBox(height: 22),
                    Text(
                      s.savedProfiles,
                      style: const TextStyle(
                        color: Color(0xFFB7C7DF),
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 10,
                      runSpacing: 10,
                      children: _savedProfiles.map((profile) {
                        return ActionChip(
                          backgroundColor: const Color(0xFF152236),
                          side: const BorderSide(color: Color(0xFF284060)),
                          avatar: CircleAvatar(
                            backgroundColor: const Color(0xFF00838F),
                            child: Text(
                              profile.initials,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 11,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                          label: Text(
                            profile.age != null
                                ? '${profile.username} (${profile.age})'
                                : profile.username,
                            style: const TextStyle(color: Colors.white),
                          ),
                          onPressed: () => _submitName(
                            profile.username,
                            age: profile.age,
                          ),
                        );
                      }).toList(),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
