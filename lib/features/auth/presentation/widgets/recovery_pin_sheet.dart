import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/formatters.dart';
import '../../data/repositories/recovery_pin_repository.dart';

Future<bool?> showRecoveryPinSheet(
  BuildContext context, {
  required bool hasExistingPin,
  bool isOptionalPrompt = false,
  RecoveryPinRepository? repository,
}) {
  return showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.white,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (_) => RecoveryPinSheet(
      hasExistingPin: hasExistingPin,
      isOptionalPrompt: isOptionalPrompt,
      repository: repository,
    ),
  );
}

class RecoveryPinSheet extends StatefulWidget {
  final bool hasExistingPin;
  final bool isOptionalPrompt;
  final RecoveryPinRepository? repository;

  const RecoveryPinSheet({
    super.key,
    required this.hasExistingPin,
    this.isOptionalPrompt = false,
    this.repository,
  });

  @override
  State<RecoveryPinSheet> createState() => _RecoveryPinSheetState();
}

class _RecoveryPinSheetState extends State<RecoveryPinSheet> {
  late final RecoveryPinRepository _repository;
  final _formKey = GlobalKey<FormState>();

  final _currentPinController = TextEditingController();
  final _newPinController = TextEditingController();
  final _confirmPinController = TextEditingController();

  static final RegExp _pinRegex = RegExp(r'^\d{6}$');

  bool _isSubmitting = false;
  bool _obscureCurrentPin = true;
  bool _obscureNewPin = true;
  bool _obscureConfirmPin = true;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _repository = widget.repository ?? RecoveryPinRepository();
  }

  @override
  void dispose() {
    _currentPinController.dispose();
    _newPinController.dispose();
    _confirmPinController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_isSubmitting) return;
    if (!_formKey.currentState!.validate()) return;

    setState(() {
      _isSubmitting = true;
      _errorMessage = null;
    });

    try {
      await _repository.setRecoveryPin(
        newPin: _newPinController.text.trim(),
        currentPin:
            widget.hasExistingPin ? _currentPinController.text.trim() : null,
      );
      if (!mounted) return;
      Navigator.pop(context, true);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = AppFormatters.mapErrorMessage(
          e,
          fallback: 'Gagal menyimpan PIN Pemulihan.',
        );
        _isSubmitting = false;
      });
    }
  }

  InputDecoration _pinInputDecoration({
    required String hint,
    required bool obscureText,
    required VoidCallback onToggleObscure,
  }) {
    return InputDecoration(
      hintText: hint,
      hintStyle: GoogleFonts.poppins(
        color: AppTheme.textLightColor,
        fontSize: 13,
      ),
      filled: true,
      fillColor: AppTheme.backgroundColor,
      prefixIcon: const Icon(
        Icons.pin_outlined,
        color: AppTheme.textLightColor,
        size: 20,
      ),
      suffixIcon: IconButton(
        icon: Icon(
          obscureText
              ? Icons.visibility_off_outlined
              : Icons.visibility_outlined,
          color: AppTheme.textLightColor,
          size: 20,
        ),
        onPressed: onToggleObscure,
      ),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: const BorderSide(color: Color(0xFFE5E7EB)),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: const BorderSide(color: Color(0xFFE5E7EB)),
      ),
      disabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: const BorderSide(color: Color(0xFFE5E7EB)),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: const BorderSide(color: Color(0xFF22C55E), width: 1.5),
      ),
    );
  }

  Widget _buildFieldLabel(String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Text(
        text,
        style: GoogleFonts.poppins(
          fontSize: 12,
          fontWeight: FontWeight.w600,
          color: AppTheme.textPrimaryColor,
        ),
      ),
    );
  }

  Widget _buildErrorBanner() {
    if (_errorMessage == null) return const SizedBox.shrink();
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFFFEF2F2),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFFECACA)),
      ),
      child: Text(
        _errorMessage!,
        style: GoogleFonts.poppins(
          fontSize: 12,
          color: const Color(0xFFB91C1C),
          fontWeight: FontWeight.w500,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    final title = widget.hasExistingPin
        ? 'Perbarui PIN Pemulihan'
        : 'Atur PIN Pemulihan';
    final subtitle = widget.hasExistingPin
        ? 'Masukkan PIN lama lalu buat PIN Pemulihan baru yang terdiri dari 6 digit angka.'
        : 'Buat 6 digit angka rahasia untuk reset kata sandi instan jika suatu saat lupa.';

    return Padding(
      padding: EdgeInsets.fromLTRB(24, 20, 24, 24 + bottomInset),
      child: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  margin: const EdgeInsets.only(bottom: 16),
                  decoration: BoxDecoration(
                    color: const Color(0xFFE5E7EB),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title,
                          style: GoogleFonts.poppins(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                            color: AppTheme.textPrimaryColor,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          subtitle,
                          style: GoogleFonts.poppins(
                            fontSize: 12,
                            color: AppTheme.textSecondaryColor,
                            height: 1.45,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton(
                    onPressed: _isSubmitting
                        ? null
                        : () => Navigator.pop(context, false),
                    icon: const Icon(
                      Icons.close_rounded,
                      color: AppTheme.textSecondaryColor,
                      size: 20,
                    ),
                    padding: EdgeInsets.zero,
                    constraints:
                        const BoxConstraints(minWidth: 32, minHeight: 32),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              _buildErrorBanner(),
              if (widget.hasExistingPin) ...[
                _buildFieldLabel('PIN Lama'),
                TextFormField(
                  controller: _currentPinController,
                  enabled: !_isSubmitting,
                  obscureText: _obscureCurrentPin,
                  keyboardType: TextInputType.number,
                  inputFormatters: [
                    FilteringTextInputFormatter.digitsOnly,
                    LengthLimitingTextInputFormatter(6),
                  ],
                  style: GoogleFonts.poppins(
                    fontSize: 14,
                    color: AppTheme.textPrimaryColor,
                  ),
                  validator: (value) {
                    final trimmed = value?.trim() ?? '';
                    if (!_pinRegex.hasMatch(trimmed)) {
                      return 'PIN lama harus terdiri dari 6 digit angka';
                    }
                    return null;
                  },
                  decoration: _pinInputDecoration(
                    hint: 'Masukkan 6 digit PIN lama',
                    obscureText: _obscureCurrentPin,
                    onToggleObscure: () {
                      setState(() {
                        _obscureCurrentPin = !_obscureCurrentPin;
                      });
                    },
                  ),
                ),
                const SizedBox(height: 16),
              ],
              _buildFieldLabel(
                widget.hasExistingPin ? 'PIN Baru' : 'PIN Pemulihan (6 Digit)',
              ),
              TextFormField(
                controller: _newPinController,
                enabled: !_isSubmitting,
                obscureText: _obscureNewPin,
                keyboardType: TextInputType.number,
                inputFormatters: [
                  FilteringTextInputFormatter.digitsOnly,
                  LengthLimitingTextInputFormatter(6),
                ],
                style: GoogleFonts.poppins(
                  fontSize: 14,
                  color: AppTheme.textPrimaryColor,
                ),
                validator: (value) {
                  final trimmed = value?.trim() ?? '';
                  if (!_pinRegex.hasMatch(trimmed)) {
                    return 'PIN harus terdiri dari 6 digit angka';
                  }
                  return null;
                },
                decoration: _pinInputDecoration(
                  hint: '6 digit angka',
                  obscureText: _obscureNewPin,
                  onToggleObscure: () {
                    setState(() {
                      _obscureNewPin = !_obscureNewPin;
                    });
                  },
                ),
              ),
              const SizedBox(height: 16),
              _buildFieldLabel(
                widget.hasExistingPin
                    ? 'Konfirmasi PIN Baru'
                    : 'Konfirmasi PIN',
              ),
              TextFormField(
                controller: _confirmPinController,
                enabled: !_isSubmitting,
                obscureText: _obscureConfirmPin,
                keyboardType: TextInputType.number,
                inputFormatters: [
                  FilteringTextInputFormatter.digitsOnly,
                  LengthLimitingTextInputFormatter(6),
                ],
                style: GoogleFonts.poppins(
                  fontSize: 14,
                  color: AppTheme.textPrimaryColor,
                ),
                validator: (value) {
                  final trimmed = value?.trim() ?? '';
                  if (trimmed.isEmpty) {
                    return 'Konfirmasi PIN tidak boleh kosong';
                  }
                  if (trimmed != _newPinController.text.trim()) {
                    return 'Konfirmasi PIN tidak sama';
                  }
                  return null;
                },
                decoration: _pinInputDecoration(
                  hint: 'Ulangi 6 digit PIN',
                  obscureText: _obscureConfirmPin,
                  onToggleObscure: () {
                    setState(() {
                      _obscureConfirmPin = !_obscureConfirmPin;
                    });
                  },
                ),
              ),
              const SizedBox(height: 20),
              SizedBox(
                width: double.infinity,
                height: 50,
                child: ElevatedButton(
                  onPressed: _isSubmitting ? null : _submit,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF22C55E),
                    disabledBackgroundColor:
                        const Color(0xFF22C55E).withValues(alpha: 0.7),
                    disabledForegroundColor: Colors.white,
                    foregroundColor: Colors.white,
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                  ),
                  child: _isSubmitting
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2.2,
                            color: Colors.white,
                          ),
                        )
                      : Text(
                          widget.hasExistingPin
                              ? 'Perbarui PIN'
                              : 'Simpan PIN',
                          style: GoogleFonts.poppins(
                            fontSize: 14,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                ),
              ),
              if (widget.isOptionalPrompt) ...[
                const SizedBox(height: 8),
                SizedBox(
                  width: double.infinity,
                  height: 44,
                  child: TextButton(
                    onPressed: _isSubmitting
                        ? null
                        : () => Navigator.pop(context, false),
                    style: TextButton.styleFrom(
                      foregroundColor: AppTheme.textSecondaryColor,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                    ),
                    child: Text(
                      'Nanti Saja',
                      style: GoogleFonts.poppins(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
