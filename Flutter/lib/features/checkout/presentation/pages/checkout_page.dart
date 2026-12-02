import 'package:flutter/material.dart';
import 'package:aplikasi_tokped/core/app_colors.dart';
import 'package:aplikasi_tokped/features/coin/data/coin_controller.dart';
import 'package:aplikasi_tokped/features/coin/presentation/widgets/coin_icon.dart';
import 'package:aplikasi_tokped/features/checkout/data/order_storage.dart';
import 'package:aplikasi_tokped/features/checkout/presentation/widgets/product_card.dart';
import 'package:aplikasi_tokped/features/notification/data/notification_controller.dart';
import 'package:aplikasi_tokped/features/notification/data/notification_data.dart';
import 'package:aplikasi_tokped/features/notification/data/notification_service.dart';
import 'package:aplikasi_tokped/features/profile/data/secure_storage.dart';
import 'package:aplikasi_tokped/features/profile/presentation/pages/register_page.dart';
import 'package:aplikasi_tokped/features/notification/presentation/widgets/notification_popup.dart';
import 'package:aplikasi_tokped/features/voucher/data/voucher_controller.dart';
import 'package:aplikasi_tokped/features/voucher/presentation/pages/widget/voucher_picker_sheet.dart';
import 'package:aplikasi_tokped/features/wallet/data/wallet_controller.dart';
import 'package:aplikasi_tokped/features/wallet/presentation/pages/topup_page.dart';

class CheckoutPage extends StatefulWidget {
  final List<CheckoutItem>? products;
  final List<CheckoutItem>? items;

  final String? title;
  final int? price;
  final String? brand;
  final String? thumbnail;
  final String? category;

  const CheckoutPage({
    super.key,
    this.products,
    this.items,
    this.title,
    this.price,
    this.brand,
    this.thumbnail,
    this.category,
  });

  @override
  State<CheckoutPage> createState() => _CheckoutPageState();
}

class _CheckoutPageState extends State<CheckoutPage> {
  List<CheckoutItem> items = [];

  int ongkir = 10000;
  String kurir = 'Reguler';

  bool isLoading = true;
  String username = '';
  String alamat = '';
  bool _paying = false;

  @override
  void initState() {
    super.initState();
    if (widget.products != null && widget.products!.isNotEmpty) {
      items = widget.products!;
    } else if (widget.items != null && widget.items!.isNotEmpty) {
      items = widget.items!;
    } else if (widget.title != null) {
      items.add(
        CheckoutItem(
          title: widget.title!,
          price: widget.price ?? 0,
          brand: widget.brand ?? '',
          thumbnail: widget.thumbnail ?? '',
          category: widget.category ?? '',
        ),
      );
    }
    loadUser();
    CoinController.instance.addListener(_onCoinChanged);
    VoucherSelection.instance.addListener(_onCoinChanged);
    VoucherCounter.instance.addListener(_onCoinChanged);
    WalletController.instance.addListener(_onCoinChanged);
    WalletController.instance.refresh();
  }

  @override
  void dispose() {
    CoinController.instance.removeListener(_onCoinChanged);
    VoucherSelection.instance.removeListener(_onCoinChanged);
    VoucherCounter.instance.removeListener(_onCoinChanged);
    WalletController.instance.removeListener(_onCoinChanged);
    super.dispose();
  }

  void _onCoinChanged() {
    if (mounted) setState(() {});
  }

  void loadUser() async {
    var data = await ProfileStorage.getProfile();
    var name = (data['username'] ?? '').trim();

    if (!mounted) return;

    // kalau belum login suruh daftar dulu
    if (name == '') {
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (context) => RegisterPage()),
      );
      return;
    }

    setState(() {
      username = name;
      alamat = (data['location'] ?? '').trim();
      isLoading = false;
    });
  }

  int getTotal() {
    int hasil = 0;
    for (var item in items) {
      hasil += item.price * item.quantity;
    }
    return hasil;
  }

  Map<String, int> getTotalPerKategori() {
    final hasil = <String, int>{};
    for (var item in items) {
      final k = item.category.trim().toLowerCase();
      hasil[k] = (hasil[k] ?? 0) + item.price * item.quantity;
    }
    return hasil;
  }

  Duration getDurasiKurir(String namaKurir) {
    if (namaKurir == 'Instant') {
      return Duration(seconds: 30);
    } else if (namaKurir == 'Fast') {
      return Duration(minutes: 1);
    } else {
      return Duration(minutes: 2);
    }
  }

  Future<void> _keTopUp() async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const TopUpPage()),
    );
    if (mounted) WalletController.instance.refresh();
  }

  void bayarSekarang(int totalBayar, int totalQty) async {
    if (_paying) return;
    setState(() => _paying = true);
    try {
      await _prosesBayar(totalBayar, totalQty);
    } finally {
      if (mounted) setState(() => _paying = false);
    }
  }

  Future<void> _prosesBayar(int totalBayar, int totalQty) async {
    // cek saldo terbaru dulu sebelum voucher kepakai
    final wallet = WalletController.instance;
    final ok = await wallet.refresh();
    if (!mounted) return;
    if (ok && wallet.balance < totalBayar) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Saldo tidak cukup, silakan top up dulu')),
      );
      return;
    }

    final voucherList = VoucherSelection.instance.discounts(
      getTotalPerKategori(),
    );
    final voucherDiscount = voucherList.fold<int>(0, (s, d) => s + d.amount);
    final voucherApi = VoucherCounter.instance.api;
    if (voucherList.isNotEmpty) {
      try {
        if (voucherApi == null) {
          throw Exception('Voucher belum siap, coba lagi');
        }
        await voucherApi.useVouchers([
          for (final d in voucherList) d.voucher.id,
        ]);
        await VoucherCounter.instance.refresh(voucherApi);
      } catch (e) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))),
        );
        return;
      }
    }
    // potong saldo
    try {
      await wallet.pay(
        totalBayar,
        description: items.length == 1
            ? 'Pembelian ${items.first.title}'
            : 'Pembelian $totalQty barang',
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))),
      );
      return;
    }

    var sekarang = DateTime.now();
    var durasi = getDurasiKurir(kurir);

    List<OrderItem> listBarang = [];
    for (var barang in items) {
      listBarang.add(
        OrderItem(
          title: barang.title,
          price: barang.price,
          brand: barang.brand,
          thumbnail: barang.thumbnail,
          quantity: barang.quantity,
          category: barang.category,
        ),
      );
    }

    var order = OrderData(
      id: sekarang.millisecondsSinceEpoch.toString(),
      items: listBarang,
      kurir: kurir,
      ongkir: ongkir,
      totalBayar: totalBayar,
      alamat: alamat,
      createdAt: sekarang,
      arriveAt: sekarang.add(durasi),
    );

    await OrderStorage.saveOrder(order);

    //kirim notifikasi pesanan berhasil
    NotificationService.createNotification(
          username: username,
          storeName: items.isNotEmpty && items.first.brand.isNotEmpty
              ? '${items.first.brand} Official'
              : 'Info Pesanan',
          title: 'Pesanan berhasil dibuat!',
          message:
              'Pembayaran sebesar Rp ${formatRp(totalBayar)} untuk $totalQty barang berhasil. Kurir $kurir sedang menyiapkan pengiriman.',
          category: NotificationCategory.order,
          imageUrl: items.isNotEmpty && items.first.thumbnail.isNotEmpty
              ? items.first.thumbnail
              : null,
          relatedEntityType: 'order',
          relatedEntityId: order.id,
        )
        .then((_) => NotificationController.instance.refreshUnreadCount())
        .catchError((_) {});

        final namaToko = items.isNotEmpty && items.first.brand.isNotEmpty
        ? '${items.first.brand} Official'
        : 'BuyBuy Store';

    NotificationService.createNotification(
          username: username,
          storeName: 'BuyBuy Pay',
          title: 'Pembayaran Berhasil',
          message:
              'Pembayaran sebesar Rp ${formatRp(totalBayar)} ke $namaToko telah berhasil diproses menggunakan Saldo.',
          category: NotificationCategory.finance,
          relatedEntityType: 'order',
          relatedEntityId: order.id,
        )
        .then((_) => NotificationController.instance.refreshUnreadCount())
        .catchError((_) {});

    // Mengurangi saldo koin yang kepakai buat potongan harga
    final coin = CoinController.instance;
    final potongan = coin.discountFor(getTotal());
    await coin.spend(coin.coinsForDiscount(potongan));
    if (!mounted) return;

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Pembayaran Berhasil'),
        content: Text('Pesanan untuk $totalQty barang berhasil dibuat!'),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.pop(ctx);
              Navigator.pop(context);
            },
            child: Text('Selesai'),
          ),
        ],
      ),
    );
    InAppNotificationPopup.show(
      context,
      storeName: items.isNotEmpty && items.first.brand.isNotEmpty
          ? '${items.first.brand} Official'
          : 'Info Pesanan',
      title: 'Pesanan berhasil dibuat!',
      message:
          'Pembayaran Rp ${formatRp(totalBayar)} untuk $totalQty barang berhasil. Cek detailnya pada notifikasi.',
      icon: Icons.local_shipping_outlined,
    );
  }

  @override
  Widget build(BuildContext context) {
    if (isLoading) {
      return Scaffold(
        backgroundColor: AppColors.paleMint,
        body: Center(
          child: CircularProgressIndicator(color: AppColors.deepGreen),
        ),
      );
    }

    int subtotal = getTotal();
    final voucherList = VoucherSelection.instance.discounts(
      getTotalPerKategori(),
    );
    int voucherDiscount = voucherList.fold(0, (s, d) => s + d.amount);
    final coin = CoinController.instance;
    // koin mengurangi sisa belanja setelah voucher
    int coinDiscount = coin.discountFor(subtotal - voucherDiscount);
    int totalBayar = subtotal - voucherDiscount - coinDiscount + ongkir;
    int totalQty = 0;
    for (var x in items) {
      totalQty += x.quantity;
    }
    final wallet = WalletController.instance;
    final saldoCukup = !wallet.loaded || wallet.balance >= totalBayar;
    final kurang = totalBayar - wallet.balance;

    return Scaffold(
      backgroundColor: AppColors.paleMint,
      appBar: AppBar(
        title: Text('Checkout', style: TextStyle(fontWeight: FontWeight.bold)),
        backgroundColor: AppColors.deepGreen,
        foregroundColor: Colors.white,
      ),
      body: Column(
        children: [
          Expanded(
            child: SingleChildScrollView(
              padding: EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: double.infinity,
                    padding: EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(
                              Icons.location_on,
                              size: 19,
                              color: AppColors.deepGreen,
                            ),
                            SizedBox(width: 6),
                            Text(
                              'Alamat Pengiriman',
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                color: AppColors.darkPine,
                              ),
                            ),
                          ],
                        ),
                        SizedBox(height: 8),
                        Text(
                          username != '' ? username : 'Nama Penerima',
                          style: TextStyle(fontWeight: FontWeight.w600),
                        ),
                        SizedBox(height: 3),
                        Text(
                          alamat != '' ? alamat : 'Belum ada alamat pengiriman',
                          style: TextStyle(
                            color: Colors.grey[600],
                            fontSize: 13,
                          ),
                        ),
                      ],
                    ),
                  ),
                  SizedBox(height: 12),

                  for (var barang in items)
                    ProductCard(
                      item: barang,
                      onAdd: () {
                        setState(() {
                          barang.quantity++;
                        });
                      },
                      onRemove: () {
                        if (barang.quantity > 1) {
                          setState(() {
                            barang.quantity--;
                          });
                        }
                      },
                    ),

                  Container(
                    padding: EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Pilihan Pengiriman',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 15,
                          ),
                        ),
                        SizedBox(height: 8),
                        opsiKurir('Reguler', 'Estimasi 2 menit', 10000),
                        opsiKurir('Fast', 'Estimasi 1 menit', 20000),
                        opsiKurir('Instant', 'Estimasi 30 detik', 30000),
                      ],
                    ),
                  ),
                  SizedBox(height: 12),

                  Container(
                    padding: EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Ringkasan Pembayaran',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 15,
                          ),
                        ),
                        SizedBox(height: 10),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text('Total Harga ($totalQty barang)'),
                            Text('Rp ${formatRp(subtotal)}'),
                          ],
                        ),
                        Padding(
                          padding: EdgeInsets.only(top: 6),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text('Ongkos Kirim ($kurir)'),
                              Text('Rp ${formatRp(ongkir)}'),
                            ],
                          ),
                        ),
                        SizedBox(height: 6),
                        VoucherSelectRow(categoryTotals: getTotalPerKategori()),
                        for (var d in voucherList)
                          Padding(
                            padding: EdgeInsets.only(top: 4),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text('Voucher ${d.voucher.category}'),
                                    Text(
                                      '${d.voucher.discountPercent}% x Rp ${formatRp(d.base)}',
                                      style: TextStyle(
                                        fontSize: 12,
                                        color: Colors.grey[600],
                                      ),
                                    ),
                                  ],
                                ),
                                Text(
                                  '- Rp ${formatRp(d.amount)}',
                                  style: TextStyle(color: AppColors.deepGreen),
                                ),
                              ],
                            ),
                          ),
                        SizedBox(height: 6),
                        Row(
                          children: [
                            CoinIcon(size: 22),
                            SizedBox(width: 8),
                            Expanded(
                              child: Text('Pakai koin (${coin.balance})'),
                            ),
                            Switch(
                              value: coin.useCoins,
                              activeColor: AppColors.deepGreen,
                              onChanged: coin.isLoggedIn && coin.balance > 0
                                  ? (v) => coin.setUseCoins(v)
                                  : null,
                            ),
                          ],
                        ),
                        if (coinDiscount > 0)
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text('Potongan Koin'),
                              Text(
                                '- Rp ${formatRp(coinDiscount)}',
                                style: TextStyle(color: AppColors.deepGreen),
                              ),
                            ],
                          ),
                        Divider(height: 22),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              'Total Tagihan',
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 16,
                              ),
                            ),
                            Text(
                              'Rp ${formatRp(totalBayar)}',
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 16,
                                color: AppColors.deepGreen,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  SizedBox(height: 12),
                  Container(
                    padding: EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(
                              Icons.account_balance_wallet_rounded,
                              size: 20,
                              color: AppColors.deepGreen,
                            ),
                            SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                'Saldo Saya',
                                style: TextStyle(fontWeight: FontWeight.bold),
                              ),
                            ),
                            Text(
                              wallet.loaded
                                  ? 'Rp ${formatRp(wallet.balance)}'
                                  : 'Memuat...',
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                color: AppColors.deepGreen,
                              ),
                            ),
                          ],
                        ),
                        if (!saldoCukup) ...[
                          SizedBox(height: 6),
                          Text(
                            'Saldo kurang Rp ${formatRp(kurang)}. Top up dulu untuk melanjutkan.',
                            style: TextStyle(
                              fontSize: 12.5,
                              color: Color(0xFFE53935),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  SizedBox(height: 10),
                ],
              ),
            ),
          ),

          Container(
            padding: EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: BoxDecoration(
              color: Colors.white,
              border: Border(top: BorderSide(color: Colors.grey.shade300)),
            ),
            child: SafeArea(
              top: false,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Total Tagihan',
                        style: TextStyle(fontSize: 12, color: Colors.grey[600]),
                      ),
                      Text(
                        'Rp ${formatRp(totalBayar)}',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          color: AppColors.deepGreen,
                        ),
                      ),
                    ],
                  ),
                  ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.deepGreen,
                      foregroundColor: Colors.white,
                    ),
                    onPressed: _paying
                        ? null
                        : (saldoCukup
                              ? () => bayarSekarang(totalBayar, totalQty)
                              : _keTopUp),
                    child: _paying
                        ? SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : Text(saldoCukup ? 'Bayar Sekarang' : 'Top Up Saldo'),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget opsiKurir(String nama, String estimasi, int harga) {
    bool dipilih = kurir == nama;
    return InkWell(
      onTap: () {
        setState(() {
          kurir = nama;
          ongkir = harga;
        });
      },
      child: Container(
        margin: EdgeInsets.only(bottom: 6),
        padding: EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(6),
          border: Border.all(
            color: dipilih ? AppColors.deepGreen : Colors.grey.shade300,
          ),
          color: dipilih ? AppColors.paleMint : Colors.white,
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '$nama (Rp ${formatRp(harga)})',
                  style: TextStyle(fontWeight: FontWeight.w500),
                ),
                Text(
                  estimasi,
                  style: TextStyle(fontSize: 12, color: Colors.grey[600]),
                ),
              ],
            ),
            if (dipilih)
              Icon(Icons.check_circle, color: AppColors.deepGreen, size: 20),
          ],
        ),
      ),
    );
  }
}
