import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/formatters.dart';
import '../../data/models/alamat_user_model.dart';
import '../../data/repositories/alamat_user_repository.dart';

Future<bool?> showAlamatFormSheet(
  BuildContext context, {
  AlamatUserModel? initialAddress,
  AlamatUserRepository? repository,
}) {
  return showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.white,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (_) => AlamatFormSheet(
      initialAddress: initialAddress,
      repository: repository,
    ),
  );
}

class AlamatFormSheet extends StatefulWidget {
  final AlamatUserModel? initialAddress;
  final AlamatUserRepository? repository;

  const AlamatFormSheet({
    super.key,
    this.initialAddress,
    this.repository,
  });

  @override
  State<AlamatFormSheet> createState() => _AlamatFormSheetState();
}

class _AlamatFormSheetState extends State<AlamatFormSheet> {
  final _formKey = GlobalKey<FormState>();
  late final AlamatUserRepository _repository;
  late final TextEditingController _labelController;
  late final TextEditingController _namaPenerimaController;
  late final TextEditingController _noHpController;
  late final TextEditingController _alamatLengkapController;

  late bool _isUtama;
  bool _isSaving = false;
  String? _formError;

  static const List<String> _labelSuggestions = ['Rumah', 'Kantor', 'Kos'];

  bool get _isEditing => widget.initialAddress != null;

  @override
  void initState() {
    super.initState();
    _repository = widget.repository ?? AlamatUserRepository();
    final address = widget.initialAddress;
    _labelController = TextEditingController(text: address?.label ?? '');
    _namaPenerimaController =
        TextEditingController(text: address?.namaPenerima ?? '');
    _noHpController = TextEditingController(text: address?.noHp ?? '');
    _alamatLengkapController =
        TextEditingController(text: address?.alamatLengkap ?? '');
    _isUtama = address?.isUtama ?? false;
  }

  @override
  void dispose() {
    _labelController.dispose();
    _namaPenerimaController.dispose();
    _noHpController.dispose();
    _alamatLengkapController.dispose();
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
        await _repository.updateAddress(
          idAlamat: widget.initialAddress!.idAlamat,
          label: _labelController.text.trim(),
          namaPenerima: _namaPenerimaController.text.trim(),
          noHp: _noHpController.text.trim(),
          alamatLengkap: _alamatLengkapController.text.trim(),
          isUtama: _isUtama,
        );
      } else {
        await _repository.createAddress(
          label: _labelController.text.trim(),
          namaPenerima: _namaPenerimaController.text.trim(),
          noHp: _noHpController.text.trim(),
          alamatLengkap: _alamatLengkapController.text.trim(),
          isUtama: _isUtama,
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
              ? 'Gagal memperbarui alamat.'
              : 'Gagal menambahkan alamat.',
        );
        _isSaving = false;
      });
    }
  }

  InputDecoration _inputDecoration({required String hint}) {
    return InputDecoration(
      hintText: hint,
      hintStyle: GoogleFonts.poppins(
        fontSize: 13,
        color: AppTheme.textLightColor,
      ),
      filled: true,
      fillColor: AppTheme.backgroundColor,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: Color(0xFFE5E7EB)),
      ),
      enabledBorder: OutlineInputBorder(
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
                  _isEditing ? 'Ubah Alamat' : 'Tambah Alamat Baru',
                  style: GoogleFonts.poppins(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: AppTheme.textPrimaryColor,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  _isEditing
                      ? 'Perbarui detail alamat pengiriman Anda.'
                      : 'Simpan alamat pengiriman untuk checkout lebih cepat.',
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
                _buildLabel('Label Alamat'),
                TextFormField(
                  controller: _labelController,
                  enabled: !_isSaving,
                  style: GoogleFonts.poppins(
                    fontSize: 13,
                    color: AppTheme.textPrimaryColor,
                  ),
                  validator: (value) {
                    if (value == null || value.trim().isEmpty) {
                      return 'Label alamat tidak boleh kosong';
                    }
                    return null;
                  },
                  decoration: _inputDecoration(hint: 'Contoh: Rumah, Kantor'),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  children: _labelSuggestions.map((item) {
                    return InkWell(
                      onTap: _isSaving
                          ? null
                          : () => setState(() => _labelController.text = item),
                      borderRadius: BorderRadius.circular(20),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: AppTheme.backgroundColor,
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(color: const Color(0xFFE5E7EB)),
                        ),
                        child: Text(
                          item,
                          style: GoogleFonts.poppins(
                            fontSize: 11,
                            fontWeight: FontWeight.w500,
                            color: AppTheme.textSecondaryColor,
                          ),
                        ),
                      ),
                    );
                  }).toList(),
                ),
                const SizedBox(height: 14),
                _buildLabel('Nama Penerima'),
                TextFormField(
                  controller: _namaPenerimaController,
                  enabled: !_isSaving,
                  style: GoogleFonts.poppins(
                    fontSize: 13,
                    color: AppTheme.textPrimaryColor,
                  ),
                  validator: (value) {
                    if (value == null || value.trim().isEmpty) {
                      return 'Nama penerima tidak boleh kosong';
                    }
                    return null;
                  },
                  decoration: _inputDecoration(hint: 'Nama lengkap penerima'),
                ),
                const SizedBox(height: 14),
                _buildLabel('No. HP Penerima'),
                TextFormField(
                  controller: _noHpController,
                  enabled: !_isSaving,
                  keyboardType: TextInputType.phone,
                  style: GoogleFonts.poppins(
                    fontSize: 13,
                    color: AppTheme.textPrimaryColor,
                  ),
                  validator: (value) {
                    final trimmed = value?.trim() ?? '';
                    if (trimmed.isEmpty) {
                      return 'Nomor HP penerima tidak boleh kosong';
                    }
                    final digitsOnly = trimmed.replaceAll(RegExp(r'[^0-9+]'), '');
                    if (digitsOnly.length < 8) {
                      return 'Nomor HP tidak valid';
                    }
                    return null;
                  },
                  decoration: _inputDecoration(hint: '081234567890'),
                ),
                const SizedBox(height: 14),
                _buildLabel('Alamat Lengkap'),
                TextFormField(
                  controller: _alamatLengkapController,
                  enabled: !_isSaving,
                  maxLines: 3,
                  style: GoogleFonts.poppins(
                    fontSize: 13,
                    color: AppTheme.textPrimaryColor,
                  ),
                  validator: (value) {
                    if (value == null || value.trim().isEmpty) {
                      return 'Alamat lengkap tidak boleh kosong';
                    }
                    return null;
                  },
                  decoration: _inputDecoration(
                    hint: 'Jalan, nomor rumah, RT/RW, kecamatan, kota...',
                  ),
                ),
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: AppTheme.backgroundColor,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: const Color(0xFFE5E7EB)),
                  ),
                  child: SwitchListTile.adaptive(
                    contentPadding: EdgeInsets.zero,
                    value: _isUtama,
                    activeTrackColor: AppTheme.primaryColor,
                    onChanged: _isSaving
                        ? null
                        : (val) => setState(() => _isUtama = val),
                    title: Text(
                      'Jadikan Alamat Utama',
                      style: GoogleFonts.poppins(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: AppTheme.textPrimaryColor,
                      ),
                    ),
                    subtitle: Text(
                      'Otomatis dipilih saat checkout.',
                      style: GoogleFonts.poppins(
                        fontSize: 11,
                        color: AppTheme.textSecondaryColor,
                      ),
                    ),
                  ),
                ),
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
                            _isEditing ? 'Simpan Perubahan' : 'Simpan Alamat',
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
