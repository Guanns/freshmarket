import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/formatters.dart';
import '../../../catalog/data/models/produk_model.dart';
import '../../../catalog/data/repositories/produk_repository.dart';

Future<bool?> showProdukFormSheet(
  BuildContext context, {
  required ProdukRepository produkRepository,
  ProdukModel? initialProduct,
}) {
  return showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.white,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (_) => ProdukFormSheet(
      produkRepository: produkRepository,
      initialProduct: initialProduct,
    ),
  );
}

class ProdukFormSheet extends StatefulWidget {
  final ProdukRepository produkRepository;
  final ProdukModel? initialProduct;

  const ProdukFormSheet({
    super.key,
    required this.produkRepository,
    this.initialProduct,
  });

  @override
  State<ProdukFormSheet> createState() => _ProdukFormSheetState();
}

class _ProdukFormSheetState extends State<ProdukFormSheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _namaController;
  late final TextEditingController _hargaController;
  late final TextEditingController _stokController;
  late final TextEditingController _gambarController;
  late final TextEditingController _deskripsiController;

  late final List<String> _categories;
  late String _selectedCategory;
  late String _selectedStatus;
  bool _isSaving = false;
  String? _formError;

  static const List<String> _defaultCategories = [
    'Buah Lokal',
    'Buah Impor',
    'Sayur',
  ];

  static const List<String> _statuses = [
    'tersedia',
    'habis',
    'nonaktif',
  ];

  bool get _isEditing => widget.initialProduct != null;

  @override
  void initState() {
    super.initState();
    final p = widget.initialProduct;
    _namaController = TextEditingController(text: p?.nama ?? '');
    _hargaController =
        TextEditingController(text: p != null ? '${p.harga}' : '');
    _stokController = TextEditingController(text: p != null ? '${p.stok}' : '');
    _gambarController = TextEditingController(text: p?.gambar ?? '');
    _deskripsiController = TextEditingController(text: p?.deskripsi ?? '');

    final initialKategori = p?.kategori.trim() ?? '';
    if (initialKategori.isNotEmpty &&
        !_defaultCategories.contains(initialKategori)) {
      _categories = [..._defaultCategories, initialKategori];
      _selectedCategory = initialKategori;
    } else {
      _categories = _defaultCategories;
      _selectedCategory =
          initialKategori.isNotEmpty ? initialKategori : _defaultCategories.first;
    }

    final initialStatus = p?.status.trim() ?? 'tersedia';
    _selectedStatus =
        _statuses.contains(initialStatus) ? initialStatus : 'tersedia';
  }

  @override
  void dispose() {
    _namaController.dispose();
    _hargaController.dispose();
    _stokController.dispose();
    _gambarController.dispose();
    _deskripsiController.dispose();
    super.dispose();
  }

  bool get _hasPreviewableUrl {
    final trimmed = _gambarController.text.trim().toLowerCase();
    return trimmed.startsWith('http://') || trimmed.startsWith('https://');
  }

  bool get _showZeroStockWarning {
    final parsedStok = int.tryParse(_stokController.text.trim());
    return parsedStok == 0 && _selectedStatus == 'tersedia';
  }

  Future<void> _submit() async {
    if (_isSaving) return;
    if (!_formKey.currentState!.validate()) return;

    final harga = int.tryParse(_hargaController.text.trim()) ?? -1;
    final stok = int.tryParse(_stokController.text.trim()) ?? -1;

    setState(() {
      _isSaving = true;
      _formError = null;
    });

    try {
      if (_isEditing) {
        await widget.produkRepository.updateProduct(
          idProduk: widget.initialProduct!.idProduk,
          nama: _namaController.text,
          kategori: _selectedCategory,
          harga: harga,
          stok: stok,
          status: _selectedStatus,
          gambar: _gambarController.text,
          deskripsi: _deskripsiController.text,
        );
      } else {
        await widget.produkRepository.createProduct(
          nama: _namaController.text,
          kategori: _selectedCategory,
          harga: harga,
          stok: stok,
          status: _selectedStatus,
          gambar: _gambarController.text,
          deskripsi: _deskripsiController.text,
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
              ? 'Gagal memperbarui produk.'
              : 'Gagal menambahkan produk.',
        );
        _isSaving = false;
      });
    }
  }

  InputDecoration _inputDecoration({
    required String hint,
  }) {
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
                  _isEditing ? 'Ubah Produk' : 'Tambah Produk',
                  style: GoogleFonts.poppins(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: AppTheme.textPrimaryColor,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Lengkapi detail produk sesuai katalog FreshMarket.',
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

                // Nama Produk
                _FieldLabel('Nama Produk'),
                TextFormField(
                  controller: _namaController,
                  enabled: !_isSaving,
                  style: GoogleFonts.poppins(
                    fontSize: 13,
                    color: AppTheme.textPrimaryColor,
                  ),
                  validator: (value) {
                    if (value == null || value.trim().isEmpty) {
                      return 'Nama produk tidak boleh kosong';
                    }
                    return null;
                  },
                  decoration: _inputDecoration(hint: 'Contoh: Apel Malang'),
                ),
                const SizedBox(height: 14),

                // Kategori Dropdown
                _FieldLabel('Kategori'),
                SmoothDropdownField<String>(
                  value: _selectedCategory,
                  items: _categories,
                  itemLabel: (val) => val,
                  enabled: !_isSaving,
                  onChanged: (val) {
                    setState(() => _selectedCategory = val);
                  },
                ),
                const SizedBox(height: 14),

                // Harga & Stok
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _FieldLabel('Harga (Rp)'),
                          TextFormField(
                            controller: _hargaController,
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
                              if (value == null || value.trim().isEmpty) {
                                return 'Harga wajib diisi';
                              }
                              final parsed = int.tryParse(value.trim());
                              if (parsed == null || parsed < 0) {
                                return 'Harga tidak valid';
                              }
                              return null;
                            },
                            decoration: _inputDecoration(hint: '25000'),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _FieldLabel('Stok'),
                          TextFormField(
                            controller: _stokController,
                            enabled: !_isSaving,
                            keyboardType: TextInputType.number,
                            inputFormatters: [
                              FilteringTextInputFormatter.digitsOnly,
                            ],
                            onChanged: (_) => setState(() {}),
                            style: GoogleFonts.poppins(
                              fontSize: 13,
                              color: AppTheme.textPrimaryColor,
                            ),
                            validator: (value) {
                              if (value == null || value.trim().isEmpty) {
                                return 'Stok wajib diisi';
                              }
                              final parsed = int.tryParse(value.trim());
                              if (parsed == null || parsed < 0) {
                                return 'Stok tidak valid';
                              }
                              return null;
                            },
                            decoration: _inputDecoration(hint: '20'),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),

                // Status Dropdown
                _FieldLabel('Status'),
                SmoothDropdownField<String>(
                  value: _selectedStatus,
                  items: _statuses,
                  itemLabel: (val) => val,
                  enabled: !_isSaving,
                  onChanged: (val) {
                    setState(() => _selectedStatus = val);
                  },
                ),
                if (_showZeroStockWarning) ...[
                  const SizedBox(height: 6),
                  Text(
                    'Stok bernilai 0. Pelanggan tidak dapat memesan produk ini; pertimbangkan mengubah status ke "habis".',
                    style: GoogleFonts.poppins(
                      fontSize: 11,
                      color: const Color(0xFFB45309),
                    ),
                  ),
                ],
                const SizedBox(height: 14),

                // URL Gambar
                _FieldLabel('URL Gambar (Opsional)'),
                TextFormField(
                  controller: _gambarController,
                  enabled: !_isSaving,
                  keyboardType: TextInputType.url,
                  onChanged: (_) => setState(() {}),
                  style: GoogleFonts.poppins(
                    fontSize: 13,
                    color: AppTheme.textPrimaryColor,
                  ),
                  validator: (value) {
                    final trimmed = value?.trim() ?? '';
                    if (trimmed.isEmpty) return null;
                    final lower = trimmed.toLowerCase();
                    if (!lower.startsWith('http://') &&
                        !lower.startsWith('https://')) {
                      return 'URL harus diawali http:// atau https://';
                    }
                    return null;
                  },
                  decoration: _inputDecoration(
                    hint: 'https://contoh.com/gambar-buah.jpg',
                  ),
                ),
                if (_hasPreviewableUrl) ...[
                  const SizedBox(height: 10),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: Container(
                      height: 110,
                      width: double.infinity,
                      color: const Color(0xFFF3F4F6),
                      child: Image.network(
                        _gambarController.text.trim(),
                        fit: BoxFit.cover,
                        errorBuilder: (_, _, _) => Center(
                          child: Text(
                            'Pratinjau gambar tidak tersedia',
                            style: GoogleFonts.poppins(
                              fontSize: 11,
                              color: AppTheme.textSecondaryColor,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 14),

                // Deskripsi
                _FieldLabel('Deskripsi (Opsional)'),
                TextFormField(
                  controller: _deskripsiController,
                  enabled: !_isSaving,
                  maxLines: 3,
                  style: GoogleFonts.poppins(
                    fontSize: 13,
                    color: AppTheme.textPrimaryColor,
                  ),
                  decoration: _inputDecoration(
                    hint: 'Keterangan singkat mengenai produk...',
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
                            _isEditing ? 'Simpan Perubahan' : 'Simpan Produk',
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

class _FieldLabel extends StatelessWidget {
  final String text;

  const _FieldLabel(this.text);

  @override
  Widget build(BuildContext context) {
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
}

class SmoothDropdownField<T> extends StatefulWidget {
  final T value;
  final List<T> items;
  final String Function(T) itemLabel;
  final ValueChanged<T> onChanged;
  final bool enabled;

  const SmoothDropdownField({
    super.key,
    required this.value,
    required this.items,
    required this.itemLabel,
    required this.onChanged,
    this.enabled = true,
  });

  @override
  State<SmoothDropdownField<T>> createState() => _SmoothDropdownFieldState<T>();
}

class _SmoothDropdownFieldState<T> extends State<SmoothDropdownField<T>> {
  bool _isOpen = false;

  void _toggle() {
    if (!widget.enabled) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _isOpen = !_isOpen;
    });
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 240),
      curve: Curves.easeInOutCubic,
      decoration: BoxDecoration(
        color: _isOpen ? Colors.white : AppTheme.backgroundColor,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: _isOpen ? AppTheme.primaryColor : const Color(0xFFE5E7EB),
          width: _isOpen ? 1.5 : 1.0,
        ),
        boxShadow: _isOpen
            ? [
                BoxShadow(
                  color: AppTheme.primaryColor.withValues(alpha: 0.08),
                  blurRadius: 10,
                  offset: const Offset(0, 3),
                ),
              ]
            : null,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Header Trigger
          InkWell(
            onTap: widget.enabled ? _toggle : null,
            borderRadius: BorderRadius.circular(12),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      widget.itemLabel(widget.value),
                      style: GoogleFonts.poppins(
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                        color: widget.enabled
                            ? AppTheme.textPrimaryColor
                            : AppTheme.textLightColor,
                      ),
                    ),
                  ),
                  AnimatedRotation(
                    turns: _isOpen ? 0.5 : 0.0,
                    duration: const Duration(milliseconds: 240),
                    curve: Curves.easeInOutCubic,
                    child: Icon(
                      Icons.keyboard_arrow_down_rounded,
                      size: 20,
                      color: _isOpen
                          ? AppTheme.primaryColor
                          : const Color(0xFF9CA3AF),
                    ),
                  ),
                ],
              ),
            ),
          ),

          // Dropdown Animated Downward Menu
          ClipRect(
            child: AnimatedSize(
              duration: const Duration(milliseconds: 240),
              curve: Curves.fastOutSlowIn,
              alignment: Alignment.topCenter,
              child: _isOpen
                  ? Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Divider(
                          height: 1,
                          thickness: 1,
                          color: Color(0xFFF3F4F6),
                        ),
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 4),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: widget.items.map((item) {
                              final isSelected = item == widget.value;
                              return Material(
                                color: Colors.transparent,
                                child: InkWell(
                                  onTap: () {
                                    widget.onChanged(item);
                                    setState(() {
                                      _isOpen = false;
                                    });
                                  },
                                  child: Container(
                                    width: double.infinity,
                                    color: isSelected
                                        ? const Color(0xFFECFDF5)
                                        : Colors.transparent,
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 14,
                                      vertical: 11,
                                    ),
                                    child: Row(
                                      children: [
                                        Expanded(
                                          child: Text(
                                            widget.itemLabel(item),
                                            style: GoogleFonts.poppins(
                                              fontSize: 13,
                                              fontWeight: isSelected
                                                  ? FontWeight.w600
                                                  : FontWeight.w400,
                                              color: isSelected
                                                  ? AppTheme.primaryDarkColor
                                                  : AppTheme.textPrimaryColor,
                                            ),
                                          ),
                                        ),
                                        if (isSelected)
                                          const Icon(
                                            Icons.check_rounded,
                                            size: 18,
                                            color: AppTheme.primaryColor,
                                          ),
                                      ],
                                    ),
                                  ),
                                ),
                              );
                            }).toList(),
                          ),
                        ),
                      ],
                    )
                  : const SizedBox.shrink(),
            ),
          ),
        ],
      ),
    );
  }
}
