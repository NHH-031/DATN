import 'package:flutter/material.dart';

import '../models/poc_models.dart';
import '../services/api_client.dart';

class CartScreen extends StatefulWidget {
  final ApiClient apiClient;
  final UserProfile user;
  final Map<String, CartLine> cart;
  final String mealTime;
  final String weather;
  final void Function(String itemId, int delta) onUpdateQuantity;
  final VoidCallback onOrderSuccess;

  const CartScreen({
    super.key,
    required this.apiClient,
    required this.user,
    required this.cart,
    required this.mealTime,
    required this.weather,
    required this.onUpdateQuantity,
    required this.onOrderSuccess,
  });

  @override
  State<CartScreen> createState() => _CartScreenState();
}

class _CartScreenState extends State<CartScreen> {
  final _noteController = TextEditingController();
  bool _isPlacing = false;

  @override
  void dispose() {
    _noteController.dispose();
    super.dispose();
  }

  int get _totalAmount =>
      widget.cart.values.fold(0, (sum, line) => sum + line.lineTotal);

  Future<void> _placeOrder() async {
    if (widget.cart.isEmpty) return;
    setState(() => _isPlacing = true);

    try {
      final order = await widget.apiClient.createOrder(
        userId: widget.user.id,
        lines: widget.cart.values.toList(),
        mealTime: widget.mealTime,
        weather: widget.weather,
        note: _noteController.text.trim(),
      );

      if (!mounted) return;
      widget.onOrderSuccess();

      await showDialog<void>(
        context: context,
        barrierDismissible: false,
        builder: (ctx) => AlertDialog(
          icon: const Icon(Icons.check_circle, color: Colors.green, size: 42),
          title: const Text('Đặt đơn giả lập thành công!'),
          content: Text(
            'Mã đơn: ${order.id}\n'
            'Tổng tiền: ${formatVnd(order.totalAmount)}\n\n'
            'Feedback Loop đã ghi nhận đơn hàng này vào lịch sử tương tác. '
            'Khi quay lại Home, điểm Collaborative Filtering (CF) sẽ tự động cập nhật.',
          ),
          actions: [
            FilledButton(
              onPressed: () {
                Navigator.pop(ctx);
                Navigator.pop(context, true);
              },
              child: const Text('Xem lại gợi ý mới'),
            ),
          ],
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Lỗi đặt đơn: $e')),
      );
    } finally {
      if (mounted) {
        setState(() => _isPlacing = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final lines = widget.cart.values.toList();

    return PopScope(
      canPop: !_isPlacing,
      child: Scaffold(
        appBar: AppBar(title: const Text('Giỏ hàng & Checkout PoC')),
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 680),
              child: lines.isEmpty
                  ? const Center(
                      child: Text('Giỏ hàng trống. Hãy thêm món từ màn hình gợi ý.'),
                    )
                  : Column(
                      children: [
                        Expanded(
                          child: ListView.separated(
                            padding: const EdgeInsets.all(16),
                            itemCount: lines.length + 1,
                            separatorBuilder: (_, _) =>
                                const SizedBox(height: 10),
                            itemBuilder: (context, index) {
                              if (index == lines.length) {
                                return TextField(
                                  controller: _noteController,
                                  decoration: const InputDecoration(
                                    labelText: 'Ghi chú cho quán (tùy chọn)',
                                    border: OutlineInputBorder(),
                                  ),
                                );
                              }
                              final line = lines[index];
                              return Card(
                                child: Padding(
                                  padding: const EdgeInsets.all(12),
                                  child: Row(
                                    children: [
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              line.item.name,
                                              style: const TextStyle(
                                                fontWeight: FontWeight.w600,
                                                fontSize: 15,
                                              ),
                                            ),
                                            const SizedBox(height: 2),
                                            Text(
                                              '${line.item.restaurantName} • ${formatVnd(line.item.price)}',
                                              style: TextStyle(
                                                color: Colors.grey.shade700,
                                                fontSize: 13,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      IconButton(
                                        onPressed: _isPlacing
                                            ? null
                                            : () {
                                                setState(() {
                                                  widget.onUpdateQuantity(
                                                      line.item.id, -1);
                                                });
                                              },
                                        icon: const Icon(
                                            Icons.remove_circle_outline),
                                      ),
                                      Text(
                                        '${line.quantity}',
                                        style: const TextStyle(
                                            fontWeight: FontWeight.bold,
                                            fontSize: 15),
                                      ),
                                      IconButton(
                                        onPressed: _isPlacing
                                            ? null
                                            : () {
                                                setState(() {
                                                  widget.onUpdateQuantity(
                                                      line.item.id, 1);
                                                });
                                              },
                                        icon: const Icon(
                                            Icons.add_circle_outline),
                                      ),
                                    ],
                                  ),
                                ),
                              );
                            },
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
                          decoration: BoxDecoration(
                            color: Theme.of(context).colorScheme.surface,
                            boxShadow: const [
                              BoxShadow(
                                blurRadius: 8,
                                color: Colors.black12,
                                offset: Offset(0, -2),
                              ),
                            ],
                          ),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  const Text('Tổng thanh toán (COD giả lập):'),
                                  Text(
                                    formatVnd(_totalAmount),
                                    style: const TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 18,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 10),
                              FilledButton.icon(
                                onPressed: _isPlacing ? null : _placeOrder,
                                icon: _isPlacing
                                    ? const SizedBox(
                                        width: 18,
                                        height: 18,
                                        child: CircularProgressIndicator(
                                            strokeWidth: 2),
                                      )
                                    : const Icon(Icons.shopping_bag_outlined),
                                label: Text(_isPlacing
                                    ? 'Đang xử lý đơn...'
                                    : 'Đặt đơn ngay'),
                                style: FilledButton.styleFrom(
                                  minimumSize: const Size.fromHeight(48),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
            ),
          ),
        ),
      ),
    );
  }
}
