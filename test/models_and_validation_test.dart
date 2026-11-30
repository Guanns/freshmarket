import 'package:flutter_test/flutter_test.dart';
import 'package:freshmarket_mobile/core/utils/formatters.dart';
import 'package:freshmarket_mobile/features/cart/data/cart_service.dart';
import 'package:freshmarket_mobile/features/cart/data/models/keranjang_model.dart';
import 'package:freshmarket_mobile/features/catalog/data/models/produk_model.dart';
import 'package:freshmarket_mobile/features/catalog/data/models/ulasan_model.dart';
import 'package:freshmarket_mobile/features/catalog/data/repositories/produk_repository.dart';
import 'package:freshmarket_mobile/features/catalog/data/repositories/ulasan_repository.dart';
import 'package:freshmarket_mobile/features/orders/data/models/detail_pesanan_model.dart';
import 'package:freshmarket_mobile/features/orders/data/models/pesanan_model.dart';
import 'package:freshmarket_mobile/features/orders/data/models/surat_jalan_model.dart';
import 'package:freshmarket_mobile/features/orders/data/repositories/pesanan_repository.dart';
import 'package:freshmarket_mobile/features/profile/data/models/alamat_user_model.dart';
import 'package:freshmarket_mobile/features/profile/data/models/user_model.dart';
import 'package:freshmarket_mobile/features/profile/data/repositories/user_repository.dart';
import 'package:freshmarket_mobile/features/promo/data/models/penggunaan_voucher_model.dart';
import 'package:freshmarket_mobile/features/promo/data/models/voucher_model.dart';

void main() {
  group('Schema Models Serialization', () {
    test('UserModel maps exact public.users columns', () {
      final json = {
        'id_user': 'uuid-123',
        'nama': 'Budi Santoso',
        'email': 'budi@example.com',
        'role': 'customer',
        'status': 'aktif',
        'no_hp': '081234567890',
        'tgl_daftar': '2026-11-28T07:00:00.000Z',
      };

      final user = UserModel.fromJson(json);
      expect(user.idUser, 'uuid-123');
      expect(user.nama, 'Budi Santoso');
      expect(user.email, 'budi@example.com');
      expect(user.role, 'customer');
      expect(user.status, 'aktif');
      expect(user.noHp, '081234567890');
      expect(user.toJson(), json);
    });

    test('ProdukModel maps exact public.produk columns and critical stock', () {
      final json = {
        'id_produk': 10,
        'nama': 'Apel Malang',
        'kategori': 'Buah Lokal',
        'harga': 25000,
        'stok': 15,
        'gambar': 'https://example.com/apel.jpg',
        'status': 'tersedia',
        'deskripsi': 'Segar langsung dari kebun',
        'sku': 'APL-001',
        'stok_minimum': 5,
        'satuan': 'kg',
        'rating_rata_rata': 4.8,
        'jumlah_ulasan': 12,
        'jumlah_favorit': 7,
      };

      final produk = ProdukModel.fromJson(json);
      expect(produk.idProduk, 10);
      expect(produk.isAvailable, isTrue);
      expect(produk.isCriticalStock, isFalse);
      expect(produk.sku, 'APL-001');
      expect(produk.stokMinimum, 5);
      expect(produk.satuan, 'kg');
      expect(produk.ratingRataRata, 4.8);
      expect(produk.jumlahUlasan, 12);
      expect(produk.jumlahFavorit, 7);
      expect(produk.toJson(), json);

      final critical = ProdukModel.fromJson({
        ...json,
        'stok': 5,
        'stok_minimum': 5,
      });
      expect(critical.isCriticalStock, isTrue);
    });

    test('VoucherModel maps exact public.voucher columns and discount rules',
        () {
      final percentVoucher = VoucherModel.fromJson({
        'kode_voucher': 'FRESH20',
        'deskripsi': 'Diskon 20%',
        'diskon': 20,
        'jenis_diskon': 'persen',
        'tgl_exp': '2027-01-01T00:00:00.000Z',
        'status_voucher': 'aktif',
        'min_belanja': 50000,
        'kuota': 100,
        'kuota_terpakai': 10,
        'maks_diskon': 25000,
      });

      expect(percentVoucher.isPersen, isTrue);
      expect(percentVoucher.hasRemainingQuota, isTrue);
      expect(percentVoucher.calculateDiscount(40000), 0);
      expect(percentVoucher.calculateDiscount(50000), 10000);
      expect(percentVoucher.calculateDiscount(200000), 25000);
      expect(percentVoucher.toJson()['kode_voucher'], 'FRESH20');
      expect(percentVoucher.toJson()['maks_diskon'], 25000);

      final nominalVoucher = VoucherModel.fromJson({
        'kode_voucher': 'POTONG15K',
        'deskripsi': null,
        'diskon': 15000,
        'jenis_diskon': 'nominal',
        'tgl_exp': '2027-01-01T00:00:00.000Z',
        'status_voucher': 'aktif',
        'kuota': 5,
        'kuota_terpakai': 5,
      });

      expect(nominalVoucher.isPersen, isFalse);
      expect(nominalVoucher.hasRemainingQuota, isFalse);
      expect(nominalVoucher.calculateDiscount(10000), 10000);
      expect(nominalVoucher.calculateDiscount(50000), 15000);
    });

    test('PesananModel and DetailPesananModel map joined Supabase response', () {
      final json = {
        'id_pesanan': 42,
        'id_user': 'uuid-123',
        'kode_voucher': 'FRESH20',
        'tgl_pesanan': '2026-11-28T08:30:00.000Z',
        'total_harga': 40000,
        'status_pesanan': 'pending',
        'ongkir': 0,
        'alamat_penerima': 'Jl. Merdeka No. 10, Bandung',
        'no_invoice': 'INV-20261128-001',
        'metode_pembayaran': 'QRIS',
        'kode_pembayaran': 'QRIS-42',
        'status_pembayaran': 'Belum Bayar',
        'batas_bayar': '2026-11-28T10:30:00.000Z',
        'potongan_diskon': 10000,
        'nama_penerima': 'Budi Santoso',
        'no_hp_penerima': '081234567890',
        'id_kasir': 'kasir-uuid-1',
        'waktu_bayar': null,
        'waktu_selesai': null,
        'detail_pesanan': [
          {
            'id_detail': 101,
            'id_pesanan': 42,
            'id_produk': 10,
            'jumlah': 2,
            'harga': 25000,
            'subtotal': 50000,
            'produk': {
              'id_produk': 10,
              'nama': 'Apel Malang',
              'kategori': 'Buah Lokal',
              'harga': 25000,
              'stok': 15,
              'gambar': null,
              'status': 'tersedia',
              'deskripsi': null,
            },
          },
        ],
      };

      final pesanan = PesananModel.fromJson(json);
      expect(pesanan.idPesanan, 42);
      expect(pesanan.noInvoice, 'INV-20261128-001');
      expect(pesanan.statusPembayaran, 'Belum Bayar');
      expect(pesanan.potonganDiskon, 10000);
      expect(pesanan.detailPesanan.length, 1);

      final DetailPesananModel detail = pesanan.detailPesanan.first;
      expect(detail.idDetail, 101);
      expect(detail.produk?.nama, 'Apel Malang');
      expect(pesanan.toJson()['alamat_penerima'], 'Jl. Merdeka No. 10, Bandung');
      expect(pesanan.toJson()['no_invoice'], 'INV-20261128-001');
      expect(detail.toJson()['subtotal'], 50000);
    });

    test('New table models serialize cleanly', () {
      final alamat = AlamatUserModel.fromJson({
        'id_alamat': 1,
        'id_user': 'uuid-123',
        'label': 'Rumah',
        'nama_penerima': 'Budi',
        'no_hp': '081234567890',
        'alamat_lengkap': 'Jl. Merdeka No. 10',
        'is_utama': true,
        'created_at': '2026-11-28T07:00:00.000Z',
      });
      expect(alamat.isUtama, isTrue);
      expect(alamat.toJson()['label'], 'Rumah');

      final keranjang = KeranjangModel.fromJson({
        'id_keranjang': 5,
        'id_user': 'uuid-123',
        'id_produk': 10,
        'jumlah': 3,
        'created_at': '2026-11-28T07:00:00.000Z',
        'produk': {
          'id_produk': 10,
          'nama': 'Apel Malang',
          'kategori': 'Buah Lokal',
          'harga': 25000,
          'stok': 15,
          'status': 'tersedia',
        },
      });
      expect(keranjang.subtotal, 75000);
      expect(keranjang.toJson()['jumlah'], 3);

      final penggunaan = PenggunaanVoucherModel.fromJson({
        'id_penggunaan': 7,
        'id_user': 'uuid-123',
        'kode_voucher': 'FRESH20',
        'id_pesanan': 42,
        'tgl_pakai': '2026-11-28T08:30:00.000Z',
      });
      expect(penggunaan.kodeVoucher, 'FRESH20');
      expect(penggunaan.toJson()['id_pesanan'], 42);

      final suratJalan = SuratJalanModel.fromJson({
        'id_surat_jalan': 9,
        'no_surat_jalan': 'SJ-2026-001',
        'id_pesanan': 42,
        'id_kasir': 'kasir-uuid-1',
        'nama_kurir': 'Agus',
        'tgl_kirim': '2026-11-28T09:00:00.000Z',
        'catatan': 'Titip di pos satpam',
      });
      expect(suratJalan.noSuratJalan, 'SJ-2026-001');
      expect(suratJalan.toJson()['nama_kurir'], 'Agus');
    });
  });

  group('Order Validation & Cart & Formatters', () {
    test('PesananRepository.validateOrderInput rejects empty alamat and jumlah <= 0',
        () {
      expect(
        () => PesananRepository.validateOrderInput(
          items: const [OrderItemInput(idProduk: 1, jumlah: 2, harga: 10000)],
          alamatPenerima: '   ',
        ),
        throwsArgumentError,
      );

      expect(
        () => PesananRepository.validateOrderInput(
          items: const [OrderItemInput(idProduk: 1, jumlah: 0, harga: 10000)],
          alamatPenerima: 'Jl. Sudirman No. 1',
        ),
        throwsArgumentError,
      );

      expect(
        () => PesananRepository.validateOrderInput(
          items: const [],
          alamatPenerima: 'Jl. Sudirman No. 1',
        ),
        throwsArgumentError,
      );

      expect(
        () => PesananRepository.validateOrderInput(
          items: const [OrderItemInput(idProduk: 1, jumlah: 2, harga: 10000)],
          alamatPenerima: 'Jl. Sudirman No. 1',
        ),
        returnsNormally,
      );
    });

    test('CartService tracks items within stock limits', () {
      final cart = CartService.forTest();
      const produk = ProdukModel(
        idProduk: 1,
        nama: 'Jeruk Sunkist',
        kategori: 'Buah',
        harga: 15000,
        stok: 3,
        status: 'tersedia',
      );

      cart.addItem(produk, quantity: 2);
      expect(cart.totalQuantity, 2);
      expect(cart.subtotal, 30000);

      cart.addItem(produk, quantity: 5);
      expect(cart.totalQuantity, 3);
      expect(cart.subtotal, 45000);

      cart.updateQuantity(1, 0);
      expect(cart.isEmpty, isTrue);
    });

    test('AppFormatters formats Rupiah cleanly', () {
      expect(AppFormatters.formatRupiah(0), 'Rp 0');
      expect(AppFormatters.formatRupiah(25000), 'Rp 25.000');
      expect(AppFormatters.formatRupiah(1500000), 'Rp 1.500.000');
    });

    test('ProdukRepository.validateProductInput validates fields strictly', () {
      expect(
        () => ProdukRepository.validateProductInput(
          nama: 'Apel Malang',
          kategori: 'Buah Lokal',
          harga: 25000,
          stok: 10,
          status: 'tersedia',
          gambar: 'https://example.com/apel.jpg',
        ),
        returnsNormally,
      );

      expect(
        () => ProdukRepository.validateProductInput(
          nama: 'Jeruk',
          kategori: 'Buah Lokal',
          harga: 15000,
          stok: 0,
          status: 'habis',
        ),
        returnsNormally,
      );

      expect(
        () => ProdukRepository.validateProductInput(
          nama: '  ',
          kategori: 'Buah Lokal',
          harga: 10000,
          stok: 5,
          status: 'tersedia',
        ),
        throwsArgumentError,
      );

      expect(
        () => ProdukRepository.validateProductInput(
          nama: 'Apel',
          kategori: '',
          harga: 10000,
          stok: 5,
          status: 'tersedia',
        ),
        throwsArgumentError,
      );

      expect(
        () => ProdukRepository.validateProductInput(
          nama: 'Apel',
          kategori: 'Buah Lokal',
          harga: -100,
          stok: 5,
          status: 'tersedia',
        ),
        throwsArgumentError,
      );

      expect(
        () => ProdukRepository.validateProductInput(
          nama: 'Apel',
          kategori: 'Buah Lokal',
          harga: 10000,
          stok: -1,
          status: 'tersedia',
        ),
        throwsArgumentError,
      );

      expect(
        () => ProdukRepository.validateProductInput(
          nama: 'Apel',
          kategori: 'Buah Lokal',
          harga: 10000,
          stok: 5,
          status: 'arsip',
        ),
        throwsArgumentError,
      );

      expect(
        () => ProdukRepository.validateProductInput(
          nama: 'Apel',
          kategori: 'Buah Lokal',
          harga: 10000,
          stok: 5,
          status: 'tersedia',
          gambar: 'ftp://example.com/apel.jpg',
        ),
        throwsArgumentError,
      );
    });

    test('UserRepository validates staff account & password inputs', () async {
      final repo = UserRepository();

      await expectLater(
        repo.createStaffAccount(
          nama: ' ',
          email: 'kasir@freshmarket.id',
          password: 'password123',
          role: 'kasir',
        ),
        throwsArgumentError,
      );

      await expectLater(
        repo.createStaffAccount(
          nama: 'Budi',
          email: 'kasir@freshmarket.id',
          password: '123',
          role: 'kasir',
        ),
        throwsArgumentError,
      );

      await expectLater(
        repo.createStaffAccount(
          nama: 'Budi',
          email: 'kasir@freshmarket.id',
          password: 'password123',
          role: 'customer',
        ),
        throwsArgumentError,
      );

      await expectLater(
        repo.updateStaffAccount(
          idUser: 'staff-1',
          nama: 'Budi',
          role: 'kasir',
          status: 'dihapus',
        ),
        throwsArgumentError,
      );

      await expectLater(
        repo.updateStaffPassword(
          targetUserId: 'staff-1',
          newPassword: '12345',
        ),
        throwsArgumentError,
      );
    });

    test('UlasanModel maps joined response and UlasanRepository validates inputs',
        () {
      final json = {
        'id_ulasan': 7,
        'id_produk': 10,
        'id_user': 'uuid-123',
        'id_pesanan': 42,
        'rating': 5,
        'komentar': 'Buahnya sangat segar dan manis!',
        'balasan_admin': 'Terima kasih sudah berbelanja di FreshMarket.',
        'tgl_ulasan': '2026-11-29T10:00:00.000Z',
        'tgl_balasan': '2026-11-29T12:00:00.000Z',
        'updated_at': '2026-11-29T12:00:00.000Z',
        'users': {'nama': 'Budi Santoso'},
        'produk': {'nama': 'Apel Malang', 'gambar': null},
      };

      final review = UlasanModel.fromJson(json);
      expect(review.idUlasan, 7);
      expect(review.rating, 5);
      expect(review.hasAdminReply, isTrue);
      expect(review.namaUser, 'Budi Santoso');
      expect(review.namaProduk, 'Apel Malang');

      expect(
        () => UlasanRepository.validateReviewInput(
          idProduk: 10,
          idPesanan: 42,
          rating: 0,
          komentar: 'Bagus',
        ),
        throwsArgumentError,
      );
      expect(
        () => UlasanRepository.validateReviewInput(
          idProduk: 10,
          idPesanan: 42,
          rating: 6,
          komentar: 'Bagus',
        ),
        throwsArgumentError,
      );
      expect(
        () => UlasanRepository.validateReviewInput(
          idProduk: 10,
          idPesanan: 42,
          rating: 5,
          komentar: '   ',
        ),
        throwsArgumentError,
      );
      expect(
        () => UlasanRepository.validateReplyInput('   '),
        throwsArgumentError,
      );
    });
  });
}
