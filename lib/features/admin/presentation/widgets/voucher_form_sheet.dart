import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/formatters.dart';
import '../../../promo/data/models/voucher_model.dart';
import '../../../promo/data/repositories/voucher_repository.dart';
import 'produk_form_sheet.dart';

Future<bool?> showVoucherFormSheet(
  BuildContext context, {
  required VoucherRepository voucherRepository,
  VoucherModel? initialVoucher,
}) {
  return showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.white,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (_) => VoucherFormSheet(
      voucherRepository: voucherRepository,
      initialVoucher: initialVoucher,
    ),
  );
}

class VoucherFormSheet extends StatefulWidget {
  final VoucherRepository voucherRepository;
  final VoucherModel? initialVoucher;

  const VoucherFormSheet({
    super.key,
    required this.voucherRepository,
    this.initialVoucher,
  });

  @override
  State<VoucherFormSheet> createState() => _VoucherFormSheetState();
}

class _VoucherFormSheetState extends State<VoucherFormSheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _kodeController;
  late final TextEditingController _deskripsiController;
  late final TextEditingController _diskonController;
  late final TextEditingController _maksDiskonController;
  late final TextEditingController _minBelanjaController;
  late final TextEditingController _kuotaController;

  late String _selectedJenis;
  late String _selectedStatus;
  late DateTime _selectedExpiry;
  bool _isSaving = false;
  String? _formError;

  static const List<String> _jenisOptions = ['nominal', 'persen'];
  static const List<String> _statusOptions = ['aktif', 'nonaktif'];

  bool get _isEditing => widget.initialVoucher != null;

  @override
  void initState() {
    super.initState();
    final v = widget.initialVoucher;
    _kodeController = TextEditingController(text: v?.kodeVoucher ?? '');
    _deskripsiController = TextEditingController(text: v?.deskripsi ?? '');
    _diskonController = TextEditingController(
      text: v != null ? v.diskon.toString() : '',
    );
    _maksDiskonController = TextEditingController(
      text: v?.maksDiskon != null ? v!.maksDiskon.toString() : '',
    );
    _minBelanjaController = TextEditingController(
      text: v != null ? v.minBelanja.toString() : '0',
    );
    _kuotaController = TextEditingController(
      text: v != null ? v.kuota.toString() : '0',
    );

    final initialJenis = v?.jenisDiskon.trim().toLowerCase() ?? 'nominal';
    _selectedJenis =
        _jenisOptions.contains(initialJenis) ? initialJenis : 'nominal';

    final initialStatus = v?.statusVoucher.trim().toLowerCase() ?? 'aktif';
    _selectedStatus =
        _statusOptions.contains(initialStatus) ? initialStatus : 'aktif';

    _selectedExpiry = v?.tglExp ?? DateTime.now().add(const Duration(days: 30));
  }

  @override
  void dispose() {
    _kodeController.dispose();
    _deskripsiController.dispose();
    _diskonController.dispose();
    _maksDiskonController.dispose();
    _minBelanjaController.dispose();
    _kuotaController.dispose();
    super.dispose();
  }

  Future<void> _pickExpiryDate() async {
    final now = DateTime.now();
    final firstDate = DateTime(now.year, now.month, now.day);
    final initialDate = _selectedExpiry.isBefore(firstDate)
        ? firstDate
        : _selectedExpiry;

    final picked = await showDatePicker(
      context: context,
      initialDate: initialDate,
      firstDate: DateTime(2020),
      lastDate: DateTime(now.year + 10),
    );
    if (picked == null || !mounted) return;

    setState(() {
      _selectedExpiry = DateTime(
        picked.year,
        picked.month,
        picked.day,
        23,
        59,
        59,
      );
    });
  }

  Future<void> _submit() async {
    if (_isSaving) return;
    if (!_formKey.currentState!.validate()) return;

    setState(() {
      _isSaving = true;
      _formError = null;
    });

    try {
      final normalizedCode = _kodeController.text.trim().toUpperCase();
      final diskon = int.parse(_diskonController.text.trim());
      final minBelanja = int.tryParse(_minBelanjaController.text.trim()) ?? 0;
      final kuota = int.tryParse(_kuotaController.text.trim()) ?? 0;
      final rawMaks = _maksDiskonController.text.trim();
      final int? maksDiskon =
          (_selectedJenis == 'persen' && rawMaks.isNotEmpty)
              ? int.tryParse(rawMaks)
              : null;

      if (_isEditing) {
        await widget.voucherRepository.updateVoucher(
          kodeVoucher: widget.initialVoucher!.kodeVoucher,
          deskripsi: _deskripsiController.text,
          diskon: diskon,
          jenisDiskon: _selectedJenis,
          tglExp: _selectedExpiry,
          statusVoucher: _selectedStatus,
          minBelanja: minBelanja,
          kuota: kuota,
          maksDiskon: maksDiskon,
        );
      } else {
        await widget.voucherRepository.createVoucher(
          kodeVoucher: normalizedCode,
          deskripsi: _deskripsiController.text,
          diskon: diskon,
          jenisDiskon: _selectedJenis,
          tglExp: _selectedExpiry,
          statusVoucher: _selectedStatus,
          minBelanja: minBelanja,
          kuota: kuota,
          maksDiskon: maksDiskon,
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
              ? 'Gagal memperbarui voucher.'
              : 'Gagal menambahkan voucher.',
        );
        _isSaving = false;
      });
    }
  }

  InputDecoration _inputDecoration({
    required String hint,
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
                  _isEditing ? 'Ubah Voucher' : 'Tambah Voucher',
                  style: GoogleFonts.poppins(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: AppTheme.textPrimaryColor,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  _isEditing
                      ? 'Perbarui detail diskon, kuota, dan masa berlaku voucher.'
                      : 'Buat promo voucher baru untuk pelanggan FreshMarket.',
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
                _buildLabel('Kode Voucher'),
                TextFormField(
                  controller: _kodeController,
                  enabled: !_isSaving && !_isEditing,
                  textCapitalization: TextCapitalization.characters,
                  style: GoogleFonts.poppins(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: _isEditing
                        ? AppTheme.textSecondaryColor
                        : AppTheme.textPrimaryColor,
                  ),
                  validator: (value) {
                    if (value == null || value.trim().isEmpty) {
                      return 'Kode voucher tidak boleh kosong';
                    }
                    return null;
                  },
                  decoration: _inputDecoration(
                    hint: 'Contoh: HEMAT10',
                    readOnly: _isEditing,
                  ),
                ),
                const SizedBox(height: 14),
                _buildLabel('Deskripsi (Opsional)'),
                TextFormField(
                  controller: _deskripsiController,
                  enabled: !_isSaving,
                  style: GoogleFonts.poppins(
                    fontSize: 13,
                    color: AppTheme.textPrimaryColor,
                  ),
                  decoration: _inputDecoration(
                    hint: 'Contoh: Diskon spesial akhir pekan',
                  ),
                ),
                const SizedBox(height: 14),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _buildLabel('Jenis Diskon'),
                          SmoothDropdownField<String>(
                            value: _selectedJenis,
                            items: _jenisOptions,
                            itemLabel: (val) =>
                                val == 'persen' ? 'PERSEN (%)' : 'NOMINAL (Rp)',
                            enabled: !_isSaving,
                            onChanged: (val) =>
                                setState(() => _selectedJenis = val),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _buildLabel(
                            _selectedJenis == 'persen'
                                ? 'Diskon (%)'
                                : 'Diskon (Rp)',
                          ),
                          TextFormField(
                            controller: _diskonController,
                            enabled: !_isSaving,
                            keyboardType: TextInputType.number,
                            inputFormatters: [
                              FilteringTextInputFormatter.digitsOnly,
                            ],
                            style: GoogleFonts.poppins(
                              fontSize: 13,
                              color: AppTheme.textPrimaryColor,
                            ),
                            validator: (value) {
                              final parsed = int.tryParse(value?.trim() ?? '');
                              if (parsed == null || parsed <= 0) {
                                return 'Harus > 0';
                              }
                              if (_selectedJenis == 'persen' && parsed > 100) {
                                return 'Maks 100%';
                              }
                              return null;
                            },
                            decoration: _inputDecoration(
                              hint:
                                  _selectedJenis == 'persen' ? '10' : '15000',
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                if (_selectedJenis == 'persen') ...[
                  const SizedBox(height: 14),
                  _buildLabel('Maksimum Diskon Rp (Opsional)'),
                  TextFormField(
                    controller: _maksDiskonController,
                    enabled: !_isSaving,
                    keyboardType: TextInputType.number,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    style: GoogleFonts.poppins(
                      fontSize: 13,
                      color: AppTheme.textPrimaryColor,
                    ),
                    decoration: _inputDecoration(
                      hint: 'Kosongkan jika tanpa batas',
                    ),
                  ),
                ],
                const SizedBox(height: 14),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _buildLabel('Min. Belanja (Rp)'),
                          TextFormField(
                            controller: _minBelanjaController,
                            enabled: !_isSaving,
                            keyboardType: TextInputType.number,
                            inputFormatters: [
                              FilteringTextInputFormatter.digitsOnly,
                            ],
                            style: GoogleFonts.poppins(
                              fontSize: 13,
                              color: AppTheme.textPrimaryColor,
                            ),
                            decoration: _inputDecoration(hint: '0'),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _buildLabel('Kuota (0 = Tanpa Batas)'),
                          TextFormField(
                            controller: _kuotaController,
                            enabled: !_isSaving,
                            keyboardType: TextInputType.number,
                            inputFormatters: [
                              FilteringTextInputFormatter.digitsOnly,
                            ],
                            style: GoogleFonts.poppins(
                              fontSize: 13,
                              color: AppTheme.textPrimaryColor,
                            ),
                            decoration: _inputDecoration(hint: '0'),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _buildLabel('Berlaku Hingga'),
                          InkWell(
                            onTap: _isSaving ? null : _pickExpiryDate,
                            borderRadius: BorderRadius.circular(12),
                            child: Container(
                              height: 48,
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 14),
                              decoration: BoxDecoration(
                                color: AppTheme.backgroundColor,
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color: const Color(0xFFE5E7EB),
                                ),
                              ),
                              child: Row(
                                children: [
                                  const Icon(
                                    Icons.calendar_today_outlined,
                                    size: 16,
                                    color: AppTheme.textSecondaryColor,
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      AppFormatters.formatDate(_selectedExpiry),
                                      style: GoogleFonts.poppins(
                                        fontSize: 12.5,
                                        color: AppTheme.textPrimaryColor,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _buildLabel('Status'),
                          SmoothDropdownField<String>(
                            value: _selectedStatus,
                            items: _statusOptions,
                            itemLabel: (val) => val.toUpperCase(),
                            enabled: !_isSaving,
                            onChanged: (val) =>
                                setState(() => _selectedStatus = val),
                          ),
                        ],
                      ),
                    ),
                  ],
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
                            _isEditing ? 'Simpan Perubahan' : 'Simpan Voucher',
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
