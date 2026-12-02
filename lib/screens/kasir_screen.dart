import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:get/get.dart';

import '../core/format_rupiah.dart';
import '../cubit/produk_cubit.dart';
import '../cubit/produk_state.dart';
import '../cubit/riwayat_cubit.dart';
import '../getx/kasir_controller.dart';
import '../models/produk.dart';
import '../widgets/keranjang_panel.dart';
import '../widgets/kolom_cari_produk.dart';
import '../widgets/placeholder_view.dart';
import '../widgets/struk_dialog.dart';

/// #HalamanKasir — Tempat mencari barang, memilih item, dan menghitung pembayaran.
///
/// Di halaman ini Anda bisa melihat **Cubit dan GetX bekerja sama**:
/// 1. Daftar katalog utama diambil dari **`ProdukCubit`** (`BlocConsumer`).
/// 2. Pencarian instan (`kataKunci`), keranjang belanja, diskon, total, dan kembalian
///    dikelola secara reaktif oleh **`KasirController` (GetX)** memakai `.obs` + `Obx`.
class KasirScreen extends StatelessWidget {
  const KasirScreen({super.key});

  void _pilihBarang(
    BuildContext context,
    KasirController kasir,
    Produk produk,
  ) {
    final berhasil = kasir.tambahKeKeranjang(produk);
    if (!berhasil) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Stok "${produk.nama}" tidak mencukupi')),
      );
    }
  }

  Future<void> _selesaikanTransaksi(
    BuildContext context,
    KasirController kasir,
  ) async {
    final produkCubit = context.read<ProdukCubit>();
    final riwayatCubit = context.read<RiwayatCubit>();

    // Ambil snapshot nilai transaksi sebelum keranjang GetX dikosongkan.
    final itemDibeli = kasir.keranjang.toList();
    final subtotal = kasir.subtotal;
    final diskonPersen = kasir.diskonPersen.value;
    final nominalDiskon = kasir.nominalDiskon;
    final totalBayar = kasir.totalBayar;
    final uangBayar = kasir.uangBayar.value;
    final kembalian = kasir.selisihBayar;

    kasir.kosongkanTransaksi();

    await produkCubit.kurangiStokSetelahTransaksi(itemDibeli);
    final nota = await riwayatCubit.catatTransaksi(
      items: itemDibeli,
      subtotal: subtotal,
      diskonPersen: diskonPersen,
      nominalDiskon: nominalDiskon,
      totalBayar: totalBayar,
      uangBayar: uangBayar,
      kembalian: kembalian,
    );

    if (!context.mounted) return;
    await StrukDialog.tampilkan(context, nota);
  }

  @override
  Widget build(BuildContext context) {
    final kasir = Get.find<KasirController>();

    return BlocConsumer<ProdukCubit, ProdukState>(
      listener: (_, state) => kasir.sinkronkanDenganStok(state.daftarProduk),
      builder: (context, state) {
        if (state.daftarProduk.isEmpty) {
          return const PlaceholderView(
            icon: Icons.point_of_sale_outlined,
            title: 'Belum ada barang untuk dijual',
            message: 'Tambahkan barang terlebih dahulu melalui tab Stok.',
          );
        }

        // #TataLetakResponsif — Di Web lebar (>= 900px) tampil 2 kolom berdampingan;
        // di HP Android (< 900px) tampil 1 kolom dengan kotak cari tetap diam (sticky) di atas.
        return LayoutBuilder(
          builder: (context, ukuran) {
            final layarLebar = ukuran.maxWidth >= 900;

            if (layarLebar) {
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    flex: 3,
                    child: Column(
                      children: [
                        Padding(
                          padding: const EdgeInsets.fromLTRB(12, 12, 12, 6),
                          child: KolomCariProduk(controller: kasir),
                        ),
                        Expanded(
                          // #FilterReaktifLebar — Hanya daftar katalog ini yang digambar ulang
                          // saat kasir mengetik di kotak pencarian!
                          child: Obx(() {
                            final hasil = kasir.saringProduk(
                              state.daftarProduk,
                            );
                            if (hasil.isEmpty) {
                              return _HasilCariKosong(
                                kataKunci: kasir.kataKunci.value.trim(),
                                onReset: kasir.bersihkanPencarian,
                              );
                            }
                            return ListView(
                              padding: const EdgeInsets.fromLTRB(12, 4, 12, 12),
                              children: _isiKatalogTersaring(
                                context,
                                kasir,
                                hasil,
                                state.daftarProduk.length,
                              ),
                            );
                          }),
                        ),
                      ],
                    ),
                  ),
                  Expanded(
                    flex: 2,
                    child: SingleChildScrollView(
                      child: KeranjangPanel(
                        controller: kasir,
                        onSelesaiTransaksi: () =>
                            _selesaikanTransaksi(context, kasir),
                      ),
                    ),
                  ),
                ],
              );
            }

            return Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 12, 12, 6),
                  child: KolomCariProduk(controller: kasir),
                ),
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.only(top: 4, bottom: 24),
                    children: [
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        // #FilterReaktifMobile — `Obx` hanya membungkus katalog,
                        // sehingga `KeranjangPanel` di bawahnya tidak ikut dirender ulang.
                        child: Obx(() {
                          final hasil = kasir.saringProduk(state.daftarProduk);
                          if (hasil.isEmpty) {
                            return _HasilCariKosong(
                              kataKunci: kasir.kataKunci.value.trim(),
                              onReset: kasir.bersihkanPencarian,
                            );
                          }
                          return Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: _isiKatalogTersaring(
                              context,
                              kasir,
                              hasil,
                              state.daftarProduk.length,
                            ),
                          );
                        }),
                      ),
                      KeranjangPanel(
                        controller: kasir,
                        onSelesaiTransaksi: () =>
                            _selesaikanTransaksi(context, kasir),
                      ),
                    ],
                  ),
                ),
              ],
            );
          },
        );
      },
    );
  }

  /// #DaftarKatalog — Menyusun keterangan jumlah hasil (jika sedang mencari) + deretan kartu barang.
  List<Widget> _isiKatalogTersaring(
    BuildContext context,
    KasirController kasir,
    List<Produk> hasil,
    int totalSemua,
  ) {
    final theme = Theme.of(context);
    final sedangMencari = kasir.kataKunci.value.trim().isNotEmpty;

    return [
      if (sedangMencari)
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 0, 4, 6),
          child: Text(
            'Menampilkan ${hasil.length} dari $totalSemua barang',
            style: theme.textTheme.labelMedium?.copyWith(
              color: theme.colorScheme.primary,
            ),
          ),
        ),
      ...hasil.map((produk) {
        final habis = produk.stok <= 0;

        return Card(
          elevation: 0,
          margin: const EdgeInsets.symmetric(vertical: 4),
          child: ListTile(
            enabled: !habis,
            onTap: habis ? null : () => _pilihBarang(context, kasir, produk),
            leading: CircleAvatar(
              backgroundColor: theme.colorScheme.secondaryContainer,
              child: const Icon(Icons.add_shopping_cart),
            ),
            title: Text(
              produk.nama,
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
            subtitle: Text(
              '${FormatRupiah.dari(produk.harga)} • Stok: ${produk.stok}',
            ),
            trailing: Obx(() {
              final qty = kasir.qtyProduk(produk.id);
              if (qty == 0) {
                return Icon(
                  habis ? Icons.block : Icons.add_circle_outline,
                  color: habis
                      ? theme.colorScheme.outline
                      : theme.colorScheme.primary,
                );
              }
              return Badge(
                label: Text('$qty dipilih'),
                backgroundColor: theme.colorScheme.primary,
              );
            }),
          ),
        );
      }),
    ];
  }
}

/// #HasilCariKosong — Info ramah saat kata kunci tidak cocok dengan barang mana pun.
class _HasilCariKosong extends StatelessWidget {
  const _HasilCariKosong({
    required this.kataKunci,
    required this.onReset,
  });

  final String kataKunci;
  final VoidCallback onReset;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 28, horizontal: 16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.search_off_rounded,
            size: 44,
            color: theme.colorScheme.outline,
          ),
          const SizedBox(height: 8),
          Text(
            'Barang "$kataKunci" tidak ditemukan',
            textAlign: TextAlign.center,
            style: theme.textTheme.titleSmall,
          ),
          const SizedBox(height: 8),
          TextButton.icon(
            onPressed: onReset,
            icon: const Icon(Icons.refresh, size: 18),
            label: const Text('Tampilkan Semua'),
          ),
        ],
      ),
    );
  }
}
