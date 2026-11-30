import 'dart:math';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../../core/services/supabase_service.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../core/widgets/state_views.dart';
import '../../../auth/presentation/pages/login_page.dart';
import '../../../orders/data/repositories/pesanan_repository.dart';
import '../../../orders/presentation/pages/payment_page.dart';
import '../../../profile/data/models/alamat_user_model.dart';
import '../../../profile/data/repositories/alamat_user_repository.dart';
import '../../../profile/presentation/widgets/alamat_form_sheet.dart';
import '../../../promo/data/models/voucher_model.dart';
import '../../../promo/data/repositories/penggunaan_voucher_repository.dart';
import '../../../promo/data/repositories/voucher_repository.dart';
import '../../data/cart_service.dart';

class CartPage extends StatefulWidget {
  const CartPage({super.key});

  @override
  State<CartPage> createState() => _CartPageState();
}

class _CartPageState extends State<CartPage> {
  final _formKey = GlobalKey<FormState>();
  final _recipientNameController = TextEditingController();
  final _recipientPhoneController = TextEditingController();
  final _addressController = TextEditingController();
  final _voucherController = TextEditingController();

  final VoucherRepository _voucherRepository = VoucherRepository();
  final PenggunaanVoucherRepository _penggunaanVoucherRepository =
      PenggunaanVoucherRepository();
  final PesananRepository _pesananRepository = PesananRepository();
  final AlamatUserRepository _alamatRepository = AlamatUserRepository();

  VoucherModel? _appliedVoucher;
  String? _selectedPaymentMethod;
  bool _isCheckingVoucher = false;
  bool _isSubmitting = false;

  bool _isLoadingAddresses = false;
  List<AlamatUserModel> _savedAddresses = const [];
  AlamatUserModel? _selectedSavedAddress;
  bool _useSavedAddress = false;
  bool _saveNewAddress = false;

  static const int _defaultOngkir = 0;

  static const List<({String category, List<String> options})>
      _paymentCategories = [
    (category: 'QRIS', options: ['QRIS Instan']),
    (
      category: 'Virtual Account',
      options: ['VA BCA', 'VA BRI', 'VA BNI', 'VA Mandiri'],
    ),
    (
      category: 'Transfer Bank Manual',
      options: [
        'Transfer BCA',
        'Transfer BRI',
        'Transfer BNI',
        'Transfer Mandiri',
      ],
    ),
  ];

  @override
  void initState() {
    super.initState();
    CartService.instance.addListener(_onCartChanged);
    if (SupabaseService.client.auth.currentUser != null) {
      _loadSavedAddresses();
    }
  }

  @override
  void dispose() {
    CartService.instance.removeListener(_onCartChanged);
    _recipientNameController.dispose();
    _recipientPhoneController.dispose();
    _addressController.dispose();
    _voucherController.dispose();
    super.dispose();
  }

  void _onCartChanged() {
    final voucher = _appliedVoucher;
    if (voucher == null || !mounted) return;

    final cart = CartService.instance;
    if (cart.isEmpty || cart.subtotal < voucher.minBelanja) {
      setState(() {
        _appliedVoucher = null;
        _voucherController.clear();
      });
      if (!cart.isEmpty && voucher.minBelanja > 0) {
        _showSnackBar(
          'Voucher ${voucher.kodeVoucher} dilepas karena subtotal kurang dari minimal belanja ${AppFormatters.formatRupiah(voucher.minBelanja)}.',
          isError: true,
        );
      }
    }
  }

  Future<void> _loadSavedAddresses({int? preferAddressId}) async {
    if (SupabaseService.client.auth.currentUser == null) return;
    setState(() => _isLoadingAddresses = true);

    try {
      final addresses = await _alamatRepository.fetchUserAddresses();
      if (!mounted) return;
      AlamatUserModel? nextSelected;
      if (addresses.isNotEmpty) {
        if (preferAddressId != null) {
          nextSelected = addresses.firstWhere(
            (a) => a.idAlamat == preferAddressId,
            orElse: () => addresses.firstWhere(
              (a) => a.isUtama,
              orElse: () => addresses.first,
            ),
          );
        } else {
          nextSelected = addresses.firstWhere(
            (a) => a.isUtama,
            orElse: () => addresses.first,
          );
        }
      }
      setState(() {
        _savedAddresses = addresses;
        _selectedSavedAddress = nextSelected;
        _useSavedAddress = addresses.isNotEmpty;
        _isLoadingAddresses = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _isLoadingAddresses = false);
    }
  }

  String? _validateVoucherEligibility({
    required VoucherModel voucher,
    required int subtotal,
    required bool alreadyUsed,
  }) {
    if (voucher.statusVoucher.trim().toLowerCase() != 'aktif') {
      return 'Voucher sedang tidak aktif';
    }
    if (!voucher.tglExp.isAfter(DateTime.now())) {
      return 'Voucher sudah kedaluwarsa';
    }
    if (!voucher.hasRemainingQuota) {
      return 'Kuota voucher sudah habis';
    }
    if (alreadyUsed) {
      return 'Anda sudah pernah menggunakan voucher ini';
    }
    if (subtotal < voucher.minBelanja) {
      return 'Minimal belanja ${AppFormatters.formatRupiah(voucher.minBelanja)}';
    }
    return null;
  }

  Future<void> _applyVoucher() async {
    if (_isCheckingVoucher || _isSubmitting) return;
    final code = _voucherController.text.trim().toUpperCase();
    if (code.isEmpty) {
      _showSnackBar('Masukkan kode voucher terlebih dahulu.', isError: true);
      return;
    }

    setState(() {
      _isCheckingVoucher = true;
    });

    try {
      final voucher = await _voucherRepository.fetchActiveVoucherByCode(code);
      if (!mounted) return;
      if (voucher == null) {
        _showSnackBar(
          'Kode voucher tidak ditemukan atau sudah tidak aktif.',
          isError: true,
        );
        return;
      }

      final alreadyUsed = await _penggunaanVoucherRepository
          .hasUserUsedVoucher(voucher.kodeVoucher);
      if (!mounted) return;

      final ineligibleReason = _validateVoucherEligibility(
        voucher: voucher,
        subtotal: CartService.instance.subtotal,
        alreadyUsed: alreadyUsed,
      );
      if (ineligibleReason != null) {
        _showSnackBar(ineligibleReason, isError: true);
        return;
      }

      setState(() {
        _appliedVoucher = voucher;
        _voucherController.text = voucher.kodeVoucher;
      });
      _showSnackBar('Voucher ${voucher.kodeVoucher} berhasil diterapkan.');
    } catch (e) {
      if (!mounted) return;
      _showSnackBar(
        AppFormatters.mapErrorMessage(
          e,
          fallback: 'Gagal memeriksa kode voucher.',
        ),
        isError: true,
      );
    } finally {
      if (mounted) {
        setState(() {
          _isCheckingVoucher = false;
        });
      }
    }
  }

  Future<void> _showVoucherPickerModal() async {
    if (_isCheckingVoucher || _isSubmitting) return;
    setState(() => _isCheckingVoucher = true);

    try {
      final results = await Future.wait([
        _voucherRepository.fetchActiveVouchers(),
        _penggunaanVoucherRepository.fetchUsedVoucherCodes(),
      ]);
      if (!mounted) return;

      final vouchers = results[0] as List<VoucherModel>;
      final usedCodes = results[1] as Set<String>;
      final subtotal = CartService.instance.subtotal;

      setState(() => _isCheckingVoucher = false);

      await showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        backgroundColor: Colors.white,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
        builder: (modalContext) {
          return SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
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
                    'Pilih Promo Voucher',
                    style: GoogleFonts.poppins(
                      fontSize: 17,
                      fontWeight: FontWeight.bold,
                      color: AppTheme.textPrimaryColor,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Promo otomatis divalidasi sesuai subtotal belanja Anda.',
                    style: GoogleFonts.poppins(
                      fontSize: 12,
                      color: AppTheme.textSecondaryColor,
                    ),
                  ),
                  const SizedBox(height: 16),
                  if (vouchers.isEmpty)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 24),
                      child: Center(
                        child: Text(
                          'Belum ada promo aktif saat ini.',
                          style: GoogleFonts.poppins(
                            fontSize: 13,
                            color: AppTheme.textSecondaryColor,
                          ),
                        ),
                      ),
                    )
                  else
                    Flexible(
                      child: ListView.separated(
                        shrinkWrap: true,
                        itemCount: vouchers.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 10),
                        itemBuilder: (_, index) {
                          final voucher = vouchers[index];
                          final alreadyUsed = usedCodes
                              .contains(voucher.kodeVoucher.toUpperCase());
                          final reason = _validateVoucherEligibility(
                            voucher: voucher,
                            subtotal: subtotal,
                            alreadyUsed: alreadyUsed,
                          );
                          final isEligible = reason == null;
                          final isSelected = _appliedVoucher?.kodeVoucher ==
                              voucher.kodeVoucher;

                          final discountText = voucher.isPersen
                              ? 'Diskon ${voucher.diskon}%${(voucher.maksDiskon != null && voucher.maksDiskon! > 0) ? ' (maks. ${AppFormatters.formatRupiah(voucher.maksDiskon!)})' : ''}'
                              : 'Potongan ${AppFormatters.formatRupiah(voucher.diskon)}';

                          return InkWell(
                            onTap: isEligible
                                ? () {
                                    setState(() {
                                      _appliedVoucher = voucher;
                                      _voucherController.text =
                                          voucher.kodeVoucher;
                                    });
                                    Navigator.pop(modalContext);
                                    _showSnackBar(
                                      'Voucher ${voucher.kodeVoucher} berhasil diterapkan.',
                                    );
                                  }
                                : null,
                            borderRadius: BorderRadius.circular(14),
                            child: Opacity(
                              opacity: isEligible ? 1.0 : 0.65,
                              child: Container(
                                padding: const EdgeInsets.all(14),
                                decoration: BoxDecoration(
                                  color: isSelected
                                      ? const Color(0xFFECFDF5)
                                      : AppTheme.backgroundColor,
                                  borderRadius: BorderRadius.circular(14),
                                  border: Border.all(
                                    color: isSelected
                                        ? AppTheme.primaryColor
                                        : const Color(0xFFE5E7EB),
                                    width: isSelected ? 1.5 : 1,
                                  ),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        Expanded(
                                          child: Text(
                                            voucher.kodeVoucher,
                                            style: GoogleFonts.poppins(
                                              fontSize: 13.5,
                                              fontWeight: FontWeight.bold,
                                              color: isEligible
                                                  ? AppTheme.primaryDarkColor
                                                  : AppTheme.textSecondaryColor,
                                            ),
                                          ),
                                        ),
                                        if (isEligible)
                                          Icon(
                                            isSelected
                                                ? Icons.check_circle_rounded
                                                : Icons.radio_button_unchecked,
                                            size: 20,
                                            color: isSelected
                                                ? AppTheme.primaryColor
                                                : AppTheme.textLightColor,
                                          )
                                        else
                                          Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 8,
                                              vertical: 3,
                                            ),
                                            decoration: BoxDecoration(
                                              color: const Color(0xFFFEF2F2),
                                              borderRadius:
                                                  BorderRadius.circular(8),
                                            ),
                                            child: Text(
                                              reason,
                                              style: GoogleFonts.poppins(
                                                fontSize: 10.5,
                                                fontWeight: FontWeight.w600,
                                                color: const Color(0xFFDC2626),
                                              ),
                                            ),
                                          ),
                                      ],
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      discountText,
                                      style: GoogleFonts.poppins(
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w600,
                                        color: AppTheme.textPrimaryColor,
                                      ),
                                    ),
                                    if (voucher.deskripsi != null &&
                                        voucher.deskripsi!.trim().isNotEmpty) ...[
                                      const SizedBox(height: 2),
                                      Text(
                                        voucher.deskripsi!,
                                        style: GoogleFonts.poppins(
                                          fontSize: 11.5,
                                          color: AppTheme.textSecondaryColor,
                                        ),
                                      ),
                                    ],
                                    const SizedBox(height: 4),
                                    Text(
                                      'Min. belanja ${AppFormatters.formatRupiah(voucher.minBelanja)} • Berlaku s/d ${AppFormatters.formatDate(voucher.tglExp)}',
                                      style: GoogleFonts.poppins(
                                        fontSize: 11,
                                        color: AppTheme.textLightColor,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                ],
              ),
            ),
          );
        },
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _isCheckingVoucher = false);
      _showSnackBar(
        AppFormatters.mapErrorMessage(
          e,
          fallback: 'Gagal memuat daftar promo.',
        ),
        isError: true,
      );
    }
  }

  Future<void> _submitOrder() async {
    if (_isSubmitting) return;
    final cart = CartService.instance;
    if (cart.isEmpty) return;

    if (_useSavedAddress && _selectedSavedAddress == null) {
      _showSnackBar('Pilih alamat pengiriman terlebih dahulu.', isError: true);
      return;
    }

    if (!_useSavedAddress && !_formKey.currentState!.validate()) return;

    final selectedMethod = _selectedPaymentMethod;
    if (selectedMethod == null || selectedMethod.isEmpty) {
      _showSnackBar('Pilih metode pembayaran terlebih dahulu.', isError: true);
      return;
    }

    final currentUser = SupabaseService.client.auth.currentUser;
    if (currentUser == null) {
      _showSnackBar(
        'Silakan masuk terlebih dahulu untuk membuat pesanan.',
        isError: true,
      );
      await Navigator.push(
        context,
        MaterialPageRoute(builder: (context) => const LoginPage()),
      );
      return;
    }

    setState(() {
      _isSubmitting = true;
    });

    try {
      late final String namaPenerima;
      late final String noHpPenerima;
      late final String alamatPenerima;

      if (_useSavedAddress && _selectedSavedAddress != null) {
        final saved = _selectedSavedAddress!;
        namaPenerima = saved.namaPenerima;
        noHpPenerima = saved.noHp;
        alamatPenerima = saved.alamatLengkap;
      } else {
        namaPenerima = _recipientNameController.text.trim();
        noHpPenerima = _recipientPhoneController.text.trim();
        alamatPenerima = _addressController.text.trim();

        if (_saveNewAddress) {
          await _alamatRepository.createAddress(
            label: 'Lainnya',
            namaPenerima: namaPenerima,
            noHp: noHpPenerima,
            alamatLengkap: alamatPenerima,
            isUtama: _savedAddresses.isEmpty,
          );
        }
      }

      final subtotal = cart.subtotal;
      final discount = _appliedVoucher?.calculateDiscount(subtotal) ?? 0;
      final now = DateTime.now();
      final rand = Random();
      final invSuffix = (1000 + rand.nextInt(9000)).toString();
      final datePart =
          '${now.year}${now.month.toString().padLeft(2, '0')}${now.day.toString().padLeft(2, '0')}';
      final noInvoice = 'INV-$datePart-$invSuffix';
      final batasBayar = now.add(const Duration(hours: 24));
      final kodePembayaran = _generateDummyPaymentCode(selectedMethod, rand);

      final createdOrder = await _pesananRepository.createOrder(
        items: cart.toOrderItems(),
        alamatPenerima: alamatPenerima,
        namaPenerima: namaPenerima,
        noHpPenerima: noHpPenerima,
        ongkir: _defaultOngkir,
        kodeVoucher: _appliedVoucher?.kodeVoucher,
        discount: discount,
        noInvoice: noInvoice,
        metodePembayaran: selectedMethod,
        kodePembayaran: kodePembayaran,
        statusPembayaran: 'Belum Bayar',
        batasBayar: batasBayar,
      );

      if (!mounted) return;
      cart.clear();
      setState(() {
        _appliedVoucher = null;
        _selectedPaymentMethod = null;
        _voucherController.clear();
        _recipientNameController.clear();
        _recipientPhoneController.clear();
        _addressController.clear();
        _saveNewAddress = false;
      });

      Navigator.pushReplacement(
        context,
        MaterialPageRoute(
          builder: (context) => PaymentPage(order: createdOrder),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      _showSnackBar(
        AppFormatters.mapErrorMessage(
          e,
          fallback: 'Gagal membuat pesanan. Silakan coba lagi.',
        ),
        isError: true,
      );
    } finally {
      if (mounted) {
        setState(() {
          _isSubmitting = false;
        });
      }
    }
  }

  String _generateDummyPaymentCode(String method, Random rand) {
    final lower = method.toLowerCase();
    if (lower.contains('qris')) {
      final code = 100000 + rand.nextInt(900000);
      return 'QRIS-$code';
    }
    if (lower.startsWith('va ')) {
      final digits = List.generate(10, (_) => rand.nextInt(10)).join();
      return '8808$digits';
    }
    final digits = List.generate(8, (_) => rand.nextInt(10)).join();
    return '1400$digits';
  }

  void _showSnackBar(String message, {bool isError = false}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          message,
          style: GoogleFonts.poppins(
            color: Colors.white,
            fontWeight: FontWeight.w500,
          ),
        ),
        backgroundColor:
            isError ? Colors.redAccent : const Color(0xFF22C55E),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
        ),
      ),
    );
  }

  Future<void> _showAddressPickerModal() async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (modalContext) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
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
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Pilih Alamat Pengiriman',
                        style: GoogleFonts.poppins(
                          fontSize: 17,
                          fontWeight: FontWeight.bold,
                          color: AppTheme.textPrimaryColor,
                        ),
                      ),
                    ),
                    TextButton.icon(
                      onPressed: () async {
                        Navigator.pop(modalContext);
                        final added = await showAlamatFormSheet(
                          context,
                          repository: _alamatRepository,
                        );
                        if (added == true && mounted) {
                          await _loadSavedAddresses();
                        }
                      },
                      icon: const Icon(Icons.add, size: 18),
                      label: Text(
                        'Baru',
                        style: GoogleFonts.poppins(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      style: TextButton.styleFrom(
                        foregroundColor: AppTheme.primaryDarkColor,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Flexible(
                  child: ListView.separated(
                    shrinkWrap: true,
                    itemCount: _savedAddresses.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 10),
                    itemBuilder: (_, index) {
                      final address = _savedAddresses[index];
                      final selected =
                          _selectedSavedAddress?.idAlamat == address.idAlamat;
                      return InkWell(
                        onTap: () {
                          setState(() {
                            _selectedSavedAddress = address;
                            _useSavedAddress = true;
                          });
                          Navigator.pop(modalContext);
                        },
                        borderRadius: BorderRadius.circular(12),
                        child: Container(
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: selected
                                ? const Color(0xFFECFDF5)
                                : AppTheme.backgroundColor,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: selected
                                  ? AppTheme.primaryColor
                                  : const Color(0xFFE5E7EB),
                              width: selected ? 1.5 : 1,
                            ),
                          ),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        Text(
                                          address.label,
                                          style: GoogleFonts.poppins(
                                            fontSize: 13,
                                            fontWeight: FontWeight.bold,
                                            color: AppTheme.textPrimaryColor,
                                          ),
                                        ),
                                        if (address.isUtama) ...[
                                          const SizedBox(width: 8),
                                          Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 6,
                                              vertical: 2,
                                            ),
                                            decoration: BoxDecoration(
                                              color: const Color(0xFFD1FAE5),
                                              borderRadius:
                                                  BorderRadius.circular(6),
                                            ),
                                            child: Text(
                                              'Utama',
                                              style: GoogleFonts.poppins(
                                                fontSize: 10,
                                                fontWeight: FontWeight.w600,
                                                color:
                                                    AppTheme.primaryDarkColor,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ],
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      '${address.namaPenerima} • ${address.noHp}',
                                      style: GoogleFonts.poppins(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w500,
                                        color: AppTheme.textPrimaryColor,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      address.alamatLengkap,
                                      style: GoogleFonts.poppins(
                                        fontSize: 12,
                                        color: AppTheme.textSecondaryColor,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 10),
                              Icon(
                                selected
                                    ? Icons.check_circle_rounded
                                    : Icons.radio_button_unchecked,
                                size: 20,
                                color: selected
                                    ? AppTheme.primaryColor
                                    : AppTheme.textLightColor,
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  InputDecoration _checkoutInputDecoration(String hint) {
    return InputDecoration(
      hintText: hint,
      hintStyle: GoogleFonts.poppins(
        fontSize: 12,
        color: AppTheme.textLightColor,
      ),
      filled: true,
      fillColor: AppTheme.backgroundColor,
      contentPadding: const EdgeInsets.all(14),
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
        borderSide: const BorderSide(color: AppTheme.primaryColor),
      ),
    );
  }

  Widget _buildAddressModeTab({
    required String label,
    required bool selected,
    required VoidCallback? onTap,
  }) {
    return Expanded(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(10),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 10),
          decoration: BoxDecoration(
            color: selected
                ? const Color(0xFFECFDF5)
                : AppTheme.backgroundColor,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: selected
                  ? AppTheme.primaryColor
                  : const Color(0xFFE5E7EB),
              width: selected ? 1.5 : 1,
            ),
          ),
          alignment: Alignment.center,
          child: Text(
            label,
            style: GoogleFonts.poppins(
              fontSize: 12,
              fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
              color: selected
                  ? AppTheme.primaryDarkColor
                  : AppTheme.textSecondaryColor,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildAddressSection() {
    final hasSaved = _savedAddresses.isNotEmpty;
    final selectedAddress = _selectedSavedAddress;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE5E7EB)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Alamat Pengiriman',
            style: GoogleFonts.poppins(
              fontSize: 13,
              fontWeight: FontWeight.bold,
              color: AppTheme.textPrimaryColor,
            ),
          ),
          const SizedBox(height: 10),
          if (_isLoadingAddresses)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 12),
              child: Center(
                child: SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: AppTheme.primaryColor,
                  ),
                ),
              ),
            )
          else ...[
            if (hasSaved) ...[
              Row(
                children: [
                  _buildAddressModeTab(
                    label: 'Alamat Tersimpan',
                    selected: _useSavedAddress,
                    onTap: _isSubmitting
                        ? null
                        : () => setState(() => _useSavedAddress = true),
                  ),
                  const SizedBox(width: 8),
                  _buildAddressModeTab(
                    label: 'Tulis Alamat Baru',
                    selected: !_useSavedAddress,
                    onTap: _isSubmitting
                        ? null
                        : () => setState(() => _useSavedAddress = false),
                  ),
                ],
              ),
              const SizedBox(height: 12),
            ],
            if (_useSavedAddress && selectedAddress != null)
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: AppTheme.backgroundColor,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: const Color(0xFFE5E7EB)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Row(
                            children: [
                              Text(
                                selectedAddress.label,
                                style: GoogleFonts.poppins(
                                  fontSize: 13,
                                  fontWeight: FontWeight.bold,
                                  color: AppTheme.textPrimaryColor,
                                ),
                              ),
                              if (selectedAddress.isUtama) ...[
                                const SizedBox(width: 8),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 6,
                                    vertical: 2,
                                  ),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFFECFDF5),
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                  child: Text(
                                    'Utama',
                                    style: GoogleFonts.poppins(
                                      fontSize: 10,
                                      fontWeight: FontWeight.w600,
                                      color: AppTheme.primaryDarkColor,
                                    ),
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                        TextButton(
                          onPressed:
                              _isSubmitting ? null : _showAddressPickerModal,
                          style: TextButton.styleFrom(
                            foregroundColor: AppTheme.primaryDarkColor,
                            padding: const EdgeInsets.symmetric(horizontal: 8),
                            minimumSize: Size.zero,
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          ),
                          child: Text(
                            'Ganti Alamat',
                            style: GoogleFonts.poppins(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      '${selectedAddress.namaPenerima} • ${selectedAddress.noHp}',
                      style: GoogleFonts.poppins(
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                        color: AppTheme.textPrimaryColor,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      selectedAddress.alamatLengkap,
                      style: GoogleFonts.poppins(
                        fontSize: 12,
                        color: AppTheme.textSecondaryColor,
                        height: 1.4,
                      ),
                    ),
                  ],
                ),
              )
            else ...[
              TextFormField(
                controller: _recipientNameController,
                enabled: !_isSubmitting,
                style: GoogleFonts.poppins(
                  fontSize: 13,
                  color: AppTheme.textPrimaryColor,
                ),
                validator: (value) {
                  if (_useSavedAddress) return null;
                  if (value == null || value.trim().isEmpty) {
                    return 'Nama penerima tidak boleh kosong';
                  }
                  return null;
                },
                decoration: _checkoutInputDecoration('Nama penerima'),
              ),
              const SizedBox(height: 10),
              TextFormField(
                controller: _recipientPhoneController,
                enabled: !_isSubmitting,
                keyboardType: TextInputType.phone,
                style: GoogleFonts.poppins(
                  fontSize: 13,
                  color: AppTheme.textPrimaryColor,
                ),
                validator: (value) {
                  if (_useSavedAddress) return null;
                  final trimmed = value?.trim() ?? '';
                  if (trimmed.isEmpty) {
                    return 'Nomor HP penerima tidak boleh kosong';
                  }
                  if (trimmed.replaceAll(RegExp(r'[^0-9+]'), '').length < 8) {
                    return 'Nomor HP tidak valid';
                  }
                  return null;
                },
                decoration: _checkoutInputDecoration('No. HP penerima'),
              ),
              const SizedBox(height: 10),
              TextFormField(
                controller: _addressController,
                enabled: !_isSubmitting,
                maxLines: 3,
                style: GoogleFonts.poppins(
                  fontSize: 13,
                  color: AppTheme.textPrimaryColor,
                ),
                validator: (value) {
                  if (_useSavedAddress) return null;
                  if (value == null || value.trim().isEmpty) {
                    return 'Alamat penerima tidak boleh kosong';
                  }
                  return null;
                },
                decoration: _checkoutInputDecoration(
                  'Masukkan alamat lengkap penerima...',
                ),
              ),
              const SizedBox(height: 6),
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                controlAffinity: ListTileControlAffinity.leading,
                dense: true,
                activeColor: AppTheme.primaryColor,
                value: _saveNewAddress,
                onChanged: _isSubmitting
                    ? null
                    : (val) => setState(() => _saveNewAddress = val ?? false),
                title: Text(
                  'Simpan ke Daftar Alamat',
                  style: GoogleFonts.poppins(
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                    color: AppTheme.textPrimaryColor,
                  ),
                ),
              ),
            ],
          ],
        ],
      ),
    );
  }

  Future<void> _showPaymentMethodModal() async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (modalContext) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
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
                  'Pilih Metode Pembayaran',
                  style: GoogleFonts.poppins(
                    fontSize: 17,
                    fontWeight: FontWeight.bold,
                    color: AppTheme.textPrimaryColor,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Pilih metode pembayaran yang ingin digunakan.',
                  style: GoogleFonts.poppins(
                    fontSize: 12,
                    color: AppTheme.textSecondaryColor,
                  ),
                ),
                const SizedBox(height: 16),
                Flexible(
                  child: SingleChildScrollView(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: _paymentCategories.map((group) {
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 14),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                group.category,
                                style: GoogleFonts.poppins(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: AppTheme.textSecondaryColor,
                                ),
                              ),
                              const SizedBox(height: 8),
                              ...group.options.map((option) {
                                final selected =
                                    _selectedPaymentMethod == option;
                                return Padding(
                                  padding: const EdgeInsets.only(bottom: 8),
                                  child: InkWell(
                                    onTap: () {
                                      setState(
                                        () => _selectedPaymentMethod = option,
                                      );
                                      Navigator.pop(modalContext);
                                    },
                                    borderRadius: BorderRadius.circular(12),
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 14,
                                        vertical: 12,
                                      ),
                                      decoration: BoxDecoration(
                                        color: selected
                                            ? const Color(0xFFECFDF5)
                                            : AppTheme.backgroundColor,
                                        borderRadius: BorderRadius.circular(12),
                                        border: Border.all(
                                          color: selected
                                              ? AppTheme.primaryColor
                                              : const Color(0xFFE5E7EB),
                                          width: selected ? 1.5 : 1,
                                        ),
                                      ),
                                      child: Row(
                                        children: [
                                          Expanded(
                                            child: Text(
                                              option,
                                              style: GoogleFonts.poppins(
                                                fontSize: 13,
                                                fontWeight: selected
                                                    ? FontWeight.w600
                                                    : FontWeight.w500,
                                                color: selected
                                                    ? AppTheme.primaryDarkColor
                                                    : AppTheme.textPrimaryColor,
                                              ),
                                            ),
                                          ),
                                          Icon(
                                            selected
                                                ? Icons.check_circle_rounded
                                                : Icons.radio_button_unchecked,
                                            size: 20,
                                            color: selected
                                                ? AppTheme.primaryColor
                                                : AppTheme.textLightColor,
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                );
                              }),
                            ],
                          ),
                        );
                      }).toList(),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.backgroundColor,
      appBar: AppBar(
        title: Text(
          'Keranjang Belanja',
          style: GoogleFonts.poppins(
            fontWeight: FontWeight.bold,
            color: AppTheme.textPrimaryColor,
          ),
        ),
      ),
      body: ListenableBuilder(
        listenable: CartService.instance,
        builder: (context, _) {
          final cart = CartService.instance;
          if (cart.isEmpty) {
            return EmptyStateView(
              icon: Icons.shopping_cart_outlined,
              title: 'Keranjang Belanja Kosong',
              subtitle:
                  'Masukkan produk segar dari katalog untuk memulai belanja.',
              actionLabel: 'Lihat Katalog',
              onAction: () => Navigator.pop(context),
            );
          }

          final subtotal = cart.subtotal;
          final discount = _appliedVoucher?.calculateDiscount(subtotal) ?? 0;
          final totalHarga = (subtotal - discount) + _defaultOngkir;

          return Form(
            key: _formKey,
            child: ListView(
              padding: const EdgeInsets.all(20),
              children: [
                ...cart.items.map(
                  (item) => Container(
                    margin: const EdgeInsets.only(bottom: 12),
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: const Color(0xFFE5E7EB)),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                item.produk.nama,
                                style: GoogleFonts.poppins(
                                  fontSize: 14,
                                  fontWeight: FontWeight.bold,
                                  color: AppTheme.textPrimaryColor,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                AppFormatters.formatRupiah(item.produk.harga),
                                style: GoogleFonts.poppins(
                                  fontSize: 12,
                                  color: AppTheme.textSecondaryColor,
                                ),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                AppFormatters.formatRupiah(item.subtotal),
                                style: GoogleFonts.poppins(
                                  fontSize: 13,
                                  fontWeight: FontWeight.bold,
                                  color: AppTheme.primaryColor,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            IconButton(
                              onPressed: _isSubmitting
                                  ? null
                                  : () => cart.updateQuantity(
                                        item.produk.idProduk,
                                        item.quantity - 1,
                                      ),
                              icon: const Icon(
                                Icons.remove_circle_outline_rounded,
                                size: 22,
                              ),
                              color: AppTheme.textSecondaryColor,
                            ),
                            Text(
                              '${item.quantity}',
                              style: GoogleFonts.poppins(
                                fontSize: 14,
                                fontWeight: FontWeight.bold,
                                color: AppTheme.textPrimaryColor,
                              ),
                            ),
                            IconButton(
                              onPressed: !_isSubmitting &&
                                      item.quantity < item.produk.stok
                                  ? () => cart.updateQuantity(
                                        item.produk.idProduk,
                                        item.quantity + 1,
                                      )
                                  : null,
                              icon: const Icon(
                                Icons.add_circle_outline_rounded,
                                size: 22,
                              ),
                              color: AppTheme.primaryColor,
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),

                const SizedBox(height: 8),

                // Voucher Box
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: const Color(0xFFE5E7EB)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            'Kode Voucher (Opsional)',
                            style: GoogleFonts.poppins(
                              fontSize: 13,
                              fontWeight: FontWeight.bold,
                              color: AppTheme.textPrimaryColor,
                            ),
                          ),
                          TextButton.icon(
                            onPressed: _isCheckingVoucher || _isSubmitting
                                ? null
                                : _showVoucherPickerModal,
                            icon: const Icon(
                              Icons.local_offer_outlined,
                              size: 15,
                            ),
                            label: Text(
                              'Pilih Promo',
                              style: GoogleFonts.poppins(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            style: TextButton.styleFrom(
                              foregroundColor: AppTheme.primaryDarkColor,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 4,
                              ),
                              minimumSize: Size.zero,
                              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                            child: TextFormField(
                              controller: _voucherController,
                              enabled: !_isSubmitting && !_isCheckingVoucher,
                              textCapitalization: TextCapitalization.characters,
                              style: GoogleFonts.poppins(
                                fontSize: 13,
                                color: AppTheme.textPrimaryColor,
                              ),
                              decoration: InputDecoration(
                                hintText: 'Contoh: HEMAT10',
                                hintStyle: GoogleFonts.poppins(
                                  fontSize: 12,
                                  color: AppTheme.textLightColor,
                                ),
                                filled: true,
                                fillColor: AppTheme.backgroundColor,
                                contentPadding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                  vertical: 12,
                                ),
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(12),
                                  borderSide: const BorderSide(
                                    color: Color(0xFFE5E7EB),
                                  ),
                                ),
                                enabledBorder: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(12),
                                  borderSide: const BorderSide(
                                    color: Color(0xFFE5E7EB),
                                  ),
                                ),
                                focusedBorder: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(12),
                                  borderSide: const BorderSide(
                                    color: AppTheme.primaryColor,
                                  ),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          SizedBox(
                            height: 46,
                            child: OutlinedButton(
                              onPressed:
                                  _isCheckingVoucher || _isSubmitting
                                      ? null
                                      : _applyVoucher,
                              style: OutlinedButton.styleFrom(
                                foregroundColor: AppTheme.primaryDarkColor,
                                side: const BorderSide(
                                  color: AppTheme.primaryColor,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                              ),
                              child: _isCheckingVoucher
                                  ? const SizedBox(
                                      width: 16,
                                      height: 16,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                        color: AppTheme.primaryColor,
                                      ),
                                    )
                                  : Text(
                                      'Pakai',
                                      style: GoogleFonts.poppins(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                            ),
                          ),
                        ],
                      ),
                      if (_appliedVoucher != null) ...[
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                'Voucher ${_appliedVoucher!.kodeVoucher} aktif (-${AppFormatters.formatRupiah(discount)})',
                                style: GoogleFonts.poppins(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: AppTheme.primaryDarkColor,
                                ),
                              ),
                            ),
                            TextButton(
                              onPressed: _isSubmitting
                                  ? null
                                  : () {
                                      setState(() {
                                        _appliedVoucher = null;
                                        _voucherController.clear();
                                      });
                                    },
                              style: TextButton.styleFrom(
                                overlayColor: Colors.transparent,
                                padding: EdgeInsets.zero,
                                minimumSize: Size.zero,
                                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                              ),
                              child: Text(
                                'Hapus',
                                style: GoogleFonts.poppins(
                                  fontSize: 12,
                                  color: const Color(0xFFEF4444),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),

                const SizedBox(height: 14),

                // Alamat Penerima
                _buildAddressSection(),

                const SizedBox(height: 14),

                // Metode Pembayaran
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: const Color(0xFFE5E7EB)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Metode Pembayaran',
                        style: GoogleFonts.poppins(
                          fontSize: 13,
                          fontWeight: FontWeight.bold,
                          color: AppTheme.textPrimaryColor,
                        ),
                      ),
                      const SizedBox(height: 10),
                      InkWell(
                        onTap: _isSubmitting ? null : _showPaymentMethodModal,
                        borderRadius: BorderRadius.circular(12),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 12,
                          ),
                          decoration: BoxDecoration(
                            color: AppTheme.backgroundColor,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: _selectedPaymentMethod != null
                                  ? AppTheme.primaryColor
                                  : const Color(0xFFE5E7EB),
                            ),
                          ),
                          child: Row(
                            children: [
                              Icon(
                                Icons.account_balance_wallet_outlined,
                                size: 20,
                                color: _selectedPaymentMethod != null
                                    ? AppTheme.primaryColor
                                    : AppTheme.textSecondaryColor,
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  _selectedPaymentMethod ??
                                      'Pilih metode pembayaran',
                                  style: GoogleFonts.poppins(
                                    fontSize: 13,
                                    fontWeight: _selectedPaymentMethod != null
                                        ? FontWeight.w600
                                        : FontWeight.w400,
                                    color: _selectedPaymentMethod != null
                                        ? AppTheme.textPrimaryColor
                                        : AppTheme.textLightColor,
                                  ),
                                ),
                              ),
                              const Icon(
                                Icons.keyboard_arrow_down_rounded,
                                size: 22,
                                color: AppTheme.textSecondaryColor,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 14),

                // Ringkasan Pembayaran
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: const Color(0xFFE5E7EB)),
                  ),
                  child: Column(
                    children: [
                      _SummaryRow(
                        label: 'Subtotal Produk',
                        value: AppFormatters.formatRupiah(subtotal),
                      ),
                      if (discount > 0) ...[
                        const SizedBox(height: 8),
                        _SummaryRow(
                          label: 'Diskon Voucher',
                          value: '-${AppFormatters.formatRupiah(discount)}',
                          valueColor: AppTheme.primaryDarkColor,
                        ),
                      ],
                      const SizedBox(height: 8),
                      _SummaryRow(
                        label: 'Ongkos Kirim',
                        value: AppFormatters.formatRupiah(_defaultOngkir),
                      ),
                      const Divider(color: Color(0xFFE5E7EB), height: 22),
                      _SummaryRow(
                        label: 'Total Harga',
                        value: AppFormatters.formatRupiah(totalHarga),
                        isBold: true,
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 20),

                SizedBox(
                  width: double.infinity,
                  height: 52,
                  child: ElevatedButton(
                    onPressed: _isSubmitting ? null : _submitOrder,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF22C55E),
                      disabledBackgroundColor:
                          const Color(0xFF22C55E).withValues(alpha: 0.7),
                      foregroundColor: Colors.white,
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                    ),
                    child: _isSubmitting
                        ? const SizedBox(
                            width: 22,
                            height: 22,
                            child: CircularProgressIndicator(
                              strokeWidth: 2.5,
                              color: Colors.white,
                            ),
                          )
                        : Text(
                            'Buat Pesanan',
                            style: GoogleFonts.poppins(
                              fontSize: 15,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _SummaryRow extends StatelessWidget {
  final String label;
  final String value;
  final bool isBold;
  final Color? valueColor;

  const _SummaryRow({
    required this.label,
    required this.value,
    this.isBold = false,
    this.valueColor,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: GoogleFonts.poppins(
            fontSize: isBold ? 14 : 13,
            fontWeight: isBold ? FontWeight.bold : FontWeight.normal,
            color:
                isBold ? AppTheme.textPrimaryColor : AppTheme.textSecondaryColor,
          ),
        ),
        Text(
          value,
          style: GoogleFonts.poppins(
            fontSize: isBold ? 15 : 13,
            fontWeight: isBold ? FontWeight.bold : FontWeight.w600,
            color: valueColor ?? AppTheme.textPrimaryColor,
          ),
        ),
      ],
    );
  }
}
