import 'package:flutter/material.dart';
import 'package:aplikasi_tokped/core/app_colors.dart';
import 'package:aplikasi_tokped/features/cart/data/cart_controller.dart';
import 'package:aplikasi_tokped/features/cart/presentation/pages/cart_page.dart';
import 'package:aplikasi_tokped/features/chat/data/seller_chat_service.dart';
import 'package:aplikasi_tokped/features/chat/presentation/pages/seller_chat_page.dart';
import 'package:aplikasi_tokped/features/checkout/presentation/pages/checkout_page.dart';
import 'package:aplikasi_tokped/features/checkout/presentation/widgets/product_card.dart'
    show formatRp;
import 'package:aplikasi_tokped/features/profile/data/secure_storage.dart';
import 'package:aplikasi_tokped/features/profile/presentation/pages/register_page.dart';
import 'package:aplikasi_tokped/models/shopping_item.dart';

import 'package:aplikasi_tokped/features/product/presentation/widget/product_detail_bottom_bar.dart';
import 'package:aplikasi_tokped/features/product/presentation/widget/product_detail_gallery.dart';
import 'package:aplikasi_tokped/features/product/presentation/widget/product_detail_info_sections.dart';
import 'package:aplikasi_tokped/features/product/presentation/widget/product_detail_price_card.dart';

class MockProductItem {
  final String title;
  final String description;
  final int price;
  final int discountPercentage;
  final double rating;
  final int stock;
  final String brand;
  final String category;
  final String sku;
  final String thumbnail;
  final List<String> images;

  const MockProductItem({
    required this.title,
    required this.description,
    required this.price,
    required this.discountPercentage,
    required this.rating,
    required this.stock,
    required this.brand,
    required this.category,
    required this.sku,
    required this.thumbnail,
    required this.images,
  });
}

class ProductDetailPage extends StatelessWidget {
  final MockProductItem? product;

  // Data asli produk
  final ShoppingItem? shoppingItem;

  const ProductDetailPage({super.key, this.product, this.shoppingItem});

  static const MockProductItem _defaultProduct = MockProductItem(
    title: 'Trail Running Shoe',
    description:
        'Lightweight mesh upper with a grippy outsole for wet trails. Designed with high durability and breathability for outdoor and running enthusiasts.',
    price: 150000,
    discountPercentage: 15,
    rating: 5.0,
    stock: 42,
    brand: 'Northpeak',
    category: 'footwear',
    sku: 'TRS-0042',
    thumbnail: 'https://trail-running-shoe.hostmora.app/trail-running-shoe1.jpg',
    images: [
      'https://trail-running-shoe.hostmora.app/trail-running-shoe1.jpg',
      'https://trail-running-shoe.hostmora.app/Trail Running Shoe2.jpeg',
    ],
  );

  // Harga di data disimpan dalam ribuan, jadi dikali 1000 sebelum diformat.
  String _rp(int price) => 'Rp ${formatRp(price * 1000)}';

  @override
  Widget build(BuildContext context) {
    final item = product ?? _defaultProduct;
    final int discountedPrice =
        (item.price * (1 - item.discountPercentage / 100)).round();

    return Scaffold(
      backgroundColor: AppColors.paleMint,
      body: CustomScrollView(
        slivers: [
          _buildAppBar(context),
          SliverToBoxAdapter(
            child: ProductDetailGallery(images: item.images),
          ),
          SliverToBoxAdapter(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SizedBox(height: 20),
                ProductDetailReveal(
                  index: 0,
                  child: ProductDetailTitleBlock(
                    brand: item.brand,
                    category: item.category,
                    title: item.title,
                    rating: item.rating,
                    shoppingItem: shoppingItem,
                  ),
                ),
                const SizedBox(height: 18),
                ProductDetailReveal(
                  index: 1,
                  child: ProductDetailPriceCard(
                    price: item.price,
                    discountedPrice: discountedPrice,
                    discountPercentage: item.discountPercentage,
                  ),
                ),
                const SizedBox(height: 14),
                ProductDetailReveal(
                  index: 2,
                  child: ProductDetailStatTiles(
                    rating: item.rating,
                    stock: item.stock,
                    discountPercentage: item.discountPercentage,
                    category: item.category,
                  ),
                ),
                const SizedBox(height: 14),
                ProductDetailReveal(
                  index: 3,
                  child: ProductDetailSpecs(
                    brand: item.brand,
                    category: item.category,
                    sku: item.sku,
                  ),
                ),
                const SizedBox(height: 14),
                ProductDetailReveal(
                  index: 4,
                  child: ProductDetailDescription(
                    description: item.description,
                  ),
                ),
                SizedBox(height: 24 + MediaQuery.of(context).padding.bottom),
              ],
            ),
          ),
        ],
      ),
      bottomNavigationBar: ProductDetailBottomBar(
        formattedPrice: _rp(discountedPrice),
        onChatTap: () => _openChat(context, item, discountedPrice),
        onAddToCart: () => _addToCart(context),
        onBuyNow: () => _buyNow(context, item, discountedPrice),
      ),
    );
  }

  Widget _buildAppBar(BuildContext context) {
    return SliverAppBar(
      pinned: true,
      backgroundColor: AppColors.white,
      surfaceTintColor: Colors.transparent,
      automaticallyImplyLeading: false,
      leadingWidth: 60,
      titleSpacing: 0,
      leading: Padding(
        padding: const EdgeInsets.only(left: 12),
        child: ProductDetailRoundButton(
          icon: Icons.arrow_back_rounded,
          onPressed: () => Navigator.maybePop(context),
        ),
      ),
      title: const Text(
        'Detail Produk',
        style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
      ),
      actions: [
        ListenableBuilder(
          listenable: CartController.instance,
          builder: (context, _) {
            return ProductDetailRoundButton(
              icon: Icons.shopping_cart_outlined,
              badgeCount: CartController.instance.totalQuantity,
              onPressed: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (context) => const CartPage()),
                );
              },
            );
          },
        ),
        const SizedBox(width: 12),
      ],
    );
  }

  void _openChat(
    BuildContext context,
    MockProductItem item,
    int discountedPrice,
  ) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => SellerChatPage(
          product: ChatProductInfo(
            title: item.title,
            brand: item.brand,
            category: item.category,
            sku: item.sku,
            description: item.description,
            thumbnail: item.thumbnail,
            price: item.price,
            discountedPrice: discountedPrice,
            discountPercentage: item.discountPercentage,
            stock: item.stock,
            rating: item.rating,
          ),
        ),
      ),
    );
  }

  void _addToCart(BuildContext context) {
    // kalau halaman dibuka tanpa data asli (produk contoh), tidak ada yang dimasukkan
    final item = shoppingItem;
    final success = item != null && CartController.instance.add(item);
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          success
              ? 'Produk berhasil ditambahkan ke keranjang'
              : 'Produk tidak bisa ditambahkan (stok habis / sudah maksimal)',
        ),
        duration: const Duration(seconds: 1),
      ),
    );
  }

  Future<void> _buyNow(
    BuildContext context,
    MockProductItem item,
    int discountedPrice,
  ) async {
    final profile = await ProfileStorage.getProfile();
    final username = profile['username']?.trim() ?? '';
    if (!context.mounted) return;

    Widget checkout() => CheckoutPage(
          title: item.title,
          price: discountedPrice,
          brand: item.brand,
          thumbnail: item.thumbnail,
        );

    if (username.isEmpty) {
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (context) => RegisterPage(
            onRegisterSuccess: () {
              Navigator.pop(context);
              Navigator.push(
                context,
                MaterialPageRoute(builder: (context) => checkout()),
              );
            },
          ),
        ),
      );
      return;
    }

    Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => checkout()),
    );
  }
}