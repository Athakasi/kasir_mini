import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../getx/kasir_controller.dart';

/// #KolomCariProduk — Kotak input pencarian barang real-time di Halaman Kasir.
/// Mirip `<input type="search" v-model="kataKunci">` di Vue.js:
/// setiap ketikan langsung dikirim ke `KasirController`, dan tombol silang (✕)
/// otomatis muncul/hilang menggunakan `Obx`.
class KolomCariProduk extends StatefulWidget {
  const KolomCariProduk({
    super.key,
    required this.controller,
  });

  final KasirController controller;

  @override
  State<KolomCariProduk> createState() => _KolomCariProdukState();
}

class _KolomCariProdukState extends State<KolomCariProduk> {
  late final TextEditingController _cariCtrl;
  late final Worker _pekerjaSinkron;

  KasirController get _kasir => widget.controller;

  @override
  void initState() {
    super.initState();
    _cariCtrl = TextEditingController(text: _kasir.kataKunci.value);

    // #WorkerEverGetX — `ever(...)` di GetX mirip `watch(kataKunci, ...)` di Vue 3:
    // memantau variabel `.obs`. Jika `kataKunci` dikosongkan dari luar (misalnya
    // saat transaksi selesai atau tombol "Tampilkan Semua" ditekan), teks di dalam
    // kotak input ikut dibersihkan secara otomatis!
    _pekerjaSinkron = ever<String>(_kasir.kataKunci, (nilaiBaru) {
      if (_cariCtrl.text != nilaiBaru) {
        _cariCtrl.text = nilaiBaru;
      }
    });
  }

  @override
  void dispose() {
    _pekerjaSinkron.dispose();
    _cariCtrl.dispose();
    super.dispose();
  }

  void _hapusKetikan() {
    _cariCtrl.clear();
    _kasir.bersihkanPencarian();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return TextField(
      controller: _cariCtrl,
      onChanged: _kasir.aturKataKunci,
      textInputAction: TextInputAction.search,
      decoration: InputDecoration(
        hintText: 'Cari nama barang...',
        prefixIcon: const Icon(Icons.search),
        filled: true,
        fillColor: theme.colorScheme.surfaceContainerLow,
        isDense: true,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide.none,
        ),
        // #TombolSilangReaktif — Hanya ikon ujung kanan ini yang dibungkus `Obx`
        // sehingga `TextField` utama tidak perlu digambar ulang saat mengetik.
        suffixIcon: Obx(() {
          if (_kasir.kataKunci.value.isEmpty) {
            return const SizedBox.shrink();
          }
          return IconButton(
            tooltip: 'Hapus pencarian',
            icon: const Icon(Icons.close),
            onPressed: _hapusKetikan,
          );
        }),
      ),
    );
  }
}
