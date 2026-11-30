import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/formatters.dart';
import '../../../profile/data/models/user_model.dart';
import '../../../profile/data/repositories/user_repository.dart';
import 'produk_form_sheet.dart';

Future<bool?> showStaffFormSheet(
  BuildContext context, {
  required UserRepository userRepository,
  UserModel? initialStaff,
  String? currentUserId,
}) {
  return showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.white,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (_) => StaffFormSheet(
      userRepository: userRepository,
      initialStaff: initialStaff,
      currentUserId: currentUserId,
    ),
  );
}

class StaffFormSheet extends StatefulWidget {
  final UserRepository userRepository;
  final UserModel? initialStaff;
  final String? currentUserId;

  const StaffFormSheet({
    super.key,
    required this.userRepository,
    this.initialStaff,
    this.currentUserId,
  });

  @override
  State<StaffFormSheet> createState() => _StaffFormSheetState();
}

class _StaffFormSheetState extends State<StaffFormSheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _namaController;
  late final TextEditingController _emailController;
  late final TextEditingController _noHpController;
  late final TextEditingController _passwordController;

  late String _selectedRole;
  bool _obscurePassword = true;
  bool _isSaving = false;
  String? _formError;

  static const List<String> _roles = ['kasir', 'admin'];
  static final RegExp _emailRegex = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');

  bool get _isEditing => widget.initialStaff != null;

  @override
  void initState() {
    super.initState();
    final staff = widget.initialStaff;
    _namaController = TextEditingController(text: staff?.nama ?? '');
    _emailController = TextEditingController(text: staff?.email ?? '');
    _noHpController = TextEditingController(text: staff?.noHp ?? '');
    _passwordController = TextEditingController();

    final initialRole = staff?.normalizedRole ?? 'kasir';
    _selectedRole = _roles.contains(initialRole) ? initialRole : 'kasir';
  }

  @override
  void dispose() {
    _namaController.dispose();
    _emailController.dispose();
    _noHpController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_isSaving) return;
    if (!_formKey.currentState!.validate()) return;

    setState(() {
      _isSaving = true;
      _formError = null;
    });

    try {
      if (_isEditing) {
        final staff = widget.initialStaff!;
        await widget.userRepository.updateStaffAccount(
          idUser: staff.idUser,
          nama: _namaController.text,
          role: _selectedRole,
          status: staff.status,
          noHp: _noHpController.text,
        );
      } else {
        await widget.userRepository.createStaffAccount(
          nama: _namaController.text,
          email: _emailController.text,
          password: _passwordController.text,
          role: _selectedRole,
          noHp: _noHpController.text,
        );
      }

      if (!mounted) return;
      Navigator.pop(context, true);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _formError = AppFormatters.mapErrorMessage(
          e,
          fallback: _isEditing
              ? 'Gagal memperbarui akun staf.'
              : 'Gagal menambahkan akun staf.',
        );
        _isSaving = false;
      });
    }
  }

  InputDecoration _inputDecoration({
    required String hint,
    Widget? suffixIcon,
    bool readOnly = false,
  }) {
    return InputDecoration(
      hintText: hint,
      hintStyle: GoogleFonts.poppins(
        fontSize: 13,
        color: AppTheme.textLightColor,
      ),
      filled: true,
      fillColor: readOnly ? const Color(0xFFF3F4F6) : AppTheme.backgroundColor,
      suffixIcon: suffixIcon,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: Color(0xFFE5E7EB)),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: Color(0xFFE5E7EB)),
      ),
      disabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: Color(0xFFE5E7EB)),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: AppTheme.primaryColor, width: 1.5),
      ),
    );
  }

  Widget _buildLabel(String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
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

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(20, 14, 20, bottomInset + 20),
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
                    decoration: BoxDecoration(
                      color: const Color(0xFFD1D5DB),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  _isEditing ? 'Ubah Akun Staf' : 'Tambah Akun Staf',
                  style: GoogleFonts.poppins(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: AppTheme.textPrimaryColor,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  _isEditing
                      ? 'Perbarui data akses akun staf.'
                      : 'Buat akun baru untuk admin atau kasir FreshMarket.',
                  style: GoogleFonts.poppins(
                    fontSize: 12,
                    color: AppTheme.textSecondaryColor,
                  ),
                ),
                if (_formError != null) ...[
                  const SizedBox(height: 12),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFEF2F2),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: const Color(0xFFFECACA)),
                    ),
                    child: Text(
                      _formError!,
                      style: GoogleFonts.poppins(
                        fontSize: 12,
                        color: const Color(0xFFB91C1C),
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 16),
                _buildLabel('Nama Lengkap'),
                TextFormField(
                  controller: _namaController,
                  enabled: !_isSaving,
                  style: GoogleFonts.poppins(
                    fontSize: 13,
                    color: AppTheme.textPrimaryColor,
                  ),
                  validator: (value) {
                    if (value == null || value.trim().isEmpty) {
                      return 'Nama lengkap tidak boleh kosong';
                    }
                    return null;
                  },
                  decoration: _inputDecoration(hint: 'Contoh: Budi Santoso'),
                ),
                const SizedBox(height: 14),
                _buildLabel('Email'),
                TextFormField(
                  controller: _emailController,
                  enabled: !_isSaving && !_isEditing,
                  keyboardType: TextInputType.emailAddress,
                  style: GoogleFonts.poppins(
                    fontSize: 13,
                    color: _isEditing
                        ? AppTheme.textSecondaryColor
                        : AppTheme.textPrimaryColor,
                  ),
                  validator: (value) {
                    if (_isEditing) return null;
                    final trimmed = value?.trim() ?? '';
                    if (trimmed.isEmpty) {
                      return 'Email tidak boleh kosong';
                    }
                    if (!_emailRegex.hasMatch(trimmed)) {
                      return 'Format email tidak valid';
                    }
                    return null;
                  },
                  decoration: _inputDecoration(
                    hint: 'kasir@freshmarket.id',
                    readOnly: _isEditing,
                  ),
                ),
                const SizedBox(height: 14),
                _buildLabel('No. HP (Opsional)'),
                TextFormField(
                  controller: _noHpController,
                  enabled: !_isSaving,
                  keyboardType: TextInputType.phone,
                  style: GoogleFonts.poppins(
                    fontSize: 13,
                    color: AppTheme.textPrimaryColor,
                  ),
                  decoration: _inputDecoration(hint: '081234567890'),
                ),
                const SizedBox(height: 14),
                _buildLabel('Role'),
                SmoothDropdownField<String>(
                  value: _selectedRole,
                  items: _roles,
                  itemLabel: (val) => val.toUpperCase(),
                  enabled: !_isSaving,
                  onChanged: (val) => setState(() => _selectedRole = val),
                ),
                if (!_isEditing) ...[
                  const SizedBox(height: 14),
                  _buildLabel('Kata Sandi'),
                  TextFormField(
                    controller: _passwordController,
                    enabled: !_isSaving,
                    obscureText: _obscurePassword,
                    style: GoogleFonts.poppins(
                      fontSize: 13,
                      color: AppTheme.textPrimaryColor,
                    ),
                    validator: (value) {
                      final text = value ?? '';
                      if (text.length < 6) {
                        return 'Kata sandi minimal 6 karakter';
                      }
                      return null;
                    },
                    decoration: _inputDecoration(
                      hint: 'Minimal 6 karakter',
                      suffixIcon: IconButton(
                        onPressed: () {
                          setState(() => _obscurePassword = !_obscurePassword);
                        },
                        icon: Icon(
                          _obscurePassword
                              ? Icons.visibility_outlined
                              : Icons.visibility_off_outlined,
                          size: 20,
                          color: AppTheme.textSecondaryColor,
                        ),
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 20),
                SizedBox(
                  width: double.infinity,
                  height: 50,
                  child: ElevatedButton(
                    onPressed: _isSaving ? null : _submit,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF22C55E),
                      disabledBackgroundColor:
                          const Color(0xFF22C55E).withValues(alpha: 0.7),
                      foregroundColor: Colors.white,
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    child: _isSaving
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(
                              strokeWidth: 2.3,
                              color: Colors.white,
                            ),
                          )
                        : Text(
                            _isEditing ? 'Simpan Perubahan' : 'Simpan Staf',
                            style: GoogleFonts.poppins(
                              fontSize: 14,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
