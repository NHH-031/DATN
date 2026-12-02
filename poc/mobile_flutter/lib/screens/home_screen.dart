import 'package:flutter/material.dart';

import '../models/poc_models.dart';
import '../services/api_client.dart';
import 'cart_screen.dart';
import 'location_picker_screen.dart';

class HomeScreen extends StatefulWidget {
  final ApiClient apiClient;
  final UserProfile user;
  final DeliveryLocation deliveryLocation;
  final void Function(DeliveryLocation location) onLocationChanged;
  final VoidCallback onResetUser;

  const HomeScreen({
    super.key,
    required this.apiClient,
    required this.user,
    required this.deliveryLocation,
    required this.onLocationChanged,
    required this.onResetUser,
  });

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  String _mealTime = 'trưa';
  String _weather = 'nắng_nóng';
  String _searchQuery = '';
  final _searchController = TextEditingController();

  bool _isLoading = true;
  String? _errorMsg;
  RecommendationResponse? _data;
  final Map<String, CartLine> _cart = {};
  final Set<String> _expandedScores = {};

  static const _mealOptions = <(String, String)>[
    ('sáng', 'Sáng'),
    ('trưa', 'Trưa'),
    ('xế', 'Xế chiều'),
    ('tối', 'Tối'),
    ('khuya', 'Đêm khuya'),
  ];

  static const _weatherOptions = <(String, String, IconData)>[
    ('nắng_nóng', 'Nắng nóng', Icons.wb_sunny_outlined),
    ('mưa_lạnh', 'Mưa lạnh', Icons.cloudy_snowing),
    ('mát_mẻ', 'Mát mẻ', Icons.air),
  ];

  @override
  void initState() {
    super.initState();
    _loadRecommendations();
  }

  @override
  void didUpdateWidget(covariant HomeScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.deliveryLocation.lat != widget.deliveryLocation.lat ||
        oldWidget.deliveryLocation.lng != widget.deliveryLocation.lng ||
        oldWidget.deliveryLocation.maxDistanceKm !=
            widget.deliveryLocation.maxDistanceKm) {
      _loadRecommendations();
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadRecommendations() async {
    setState(() {
      _isLoading = true;
      _errorMsg = null;
    });
    try {
      final res = await widget.apiClient.fetchRecommendations(
        userId: widget.user.id,
        mealTime: _mealTime,
        weather: _weather,
        lat: widget.deliveryLocation.lat,
        lng: widget.deliveryLocation.lng,
        maxDistanceKm: widget.deliveryLocation.maxDistanceKm,
        topK: 15,
        search: _searchQuery,
      );
      if (!mounted) return;
      setState(() => _data = res);
    } catch (e) {
      if (!mounted) return;
      setState(() => _errorMsg = e.toString());
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _openLocationPicker() async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (ctx) => LocationPickerScreen(
          apiClient: widget.apiClient,
          initialLocation: widget.deliveryLocation,
          isEditingFromHome: true,
          onConfirmed: (newLoc) {
            widget.onLocationChanged(newLoc);
            Navigator.pop(ctx);
          },
        ),
      ),
    );
  }

  void _updateCart(MenuItem item, int delta) {
    setState(() {
      final existing = _cart[item.id];
      final nextQty = (existing?.quantity ?? 0) + delta;
      if (nextQty <= 0) {
        _cart.remove(item.id);
      } else {
        _cart[item.id] = CartLine(item: item, quantity: nextQty);
      }
    });

    if (delta > 0) {
      widget.apiClient.logInteraction(
        userId: widget.user.id,
        itemId: item.id,
        eventType: 'add_to_cart',
        mealTime: _mealTime,
        weather: _weather,
      );
    }
  }

  int get _cartCount =>
      _cart.values.fold(0, (sum, line) => sum + line.quantity);

  int get _cartTotal =>
      _cart.values.fold(0, (sum, line) => sum + line.lineTotal);

  Future<void> _openCart() async {
    final placedOrder = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => CartScreen(
          apiClient: widget.apiClient,
          user: widget.user,
          cart: _cart,
          mealTime: _mealTime,
          weather: _weather,
          onUpdateQuantity: (itemId, delta) {
            final line = _cart[itemId];
            if (line != null) _updateCart(line.item, delta);
          },
          onOrderSuccess: () => setState(() => _cart.clear()),
        ),
      ),
    );
    if (placedOrder == true) {
      _loadRecommendations();
    }
  }

  Future<void> _showOrdersHistory() async {
    try {
      final orders = await widget.apiClient.fetchOrders(widget.user.id);
      if (!mounted) return;
      await showModalBottomSheet<void>(
        context: context,
        showDragHandle: true,
        builder: (ctx) => SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            child: orders.isEmpty
                ? const SizedBox(
                    height: 160,
                    child: Center(child: Text('Bạn chưa có đơn hàng nào.')),
                  )
                : ListView.builder(
                    shrinkWrap: true,
                    itemCount: orders.length,
                    itemBuilder: (_, idx) {
                      final o = orders[idx];
                      return ListTile(
                        leading: const Icon(Icons.receipt_long),
                        title: Text('Đơn ${o.id} • ${formatVnd(o.totalAmount)}'),
                        subtitle: Text(
                          o.items
                              .map((it) => '${it['quantity']}x ${it['name']}')
                              .join(', '),
                        ),
                        trailing: Chip(label: Text(o.status)),
                      );
                    },
                  ),
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Không tải được lịch sử đơn: $e')),
      );
    }
  }

  void _showDishDetail(RecommendedItem rec) {
    widget.apiClient.logInteraction(
      userId: widget.user.id,
      itemId: rec.item.id,
      eventType: 'click',
      mealTime: _mealTime,
      weather: _weather,
    );

    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                rec.item.name,
                style:
                    const TextStyle(fontSize: 19, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 4),
              Text(
                '${rec.restaurant.name} (${rec.restaurant.area}) • ${rec.restaurant.distanceKm} km',
                style: TextStyle(color: Colors.grey.shade700),
              ),
              const SizedBox(height: 10),
              Text(rec.item.description),
              const SizedBox(height: 10),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  Chip(label: Text('${rec.item.calories} kcal')),
                  Chip(label: Text(rec.item.category)),
                  ...rec.item.flavorTags.map((t) => Chip(label: Text(t))),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                'Lý do AI gợi ý: ${rec.reason}',
                style: TextStyle(
                  color: Theme.of(context).colorScheme.primary,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 16),
              FilledButton.icon(
                onPressed: () {
                  _updateCart(rec.item, 1);
                  Navigator.pop(ctx);
                },
                icon: const Icon(Icons.add_shopping_cart),
                label: Text('Thêm vào giỏ • ${formatVnd(rec.item.price)}'),
                style: FilledButton.styleFrom(
                  minimumSize: const Size.fromHeight(46),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final recs = _data?.recommendations ?? const <RecommendedItem>[];
    final isColdStart =
        recs.isNotEmpty ? recs.first.scoreBreakdown.isColdStart : true;

    return PopScope(
      canPop: _searchQuery.isEmpty,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        if (_searchQuery.isNotEmpty) {
          _searchController.clear();
          setState(() => _searchQuery = '');
          _loadRecommendations();
        }
      },
      child: Scaffold(
        appBar: AppBar(
          title: InkWell(
            onTap: _openLocationPicker,
            borderRadius: BorderRadius.circular(8),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.location_on, size: 16, color: cs.error),
                      const SizedBox(width: 4),
                      const Text(
                        'Giao đến:',
                        style: TextStyle(fontSize: 12),
                      ),
                      const SizedBox(width: 4),
                      Text(
                        '(≤ ${widget.deliveryLocation.maxDistanceKm.toInt()} km)',
                        style: TextStyle(fontSize: 12, color: cs.primary),
                      ),
                      const Icon(Icons.keyboard_arrow_down, size: 18),
                    ],
                  ),
                  Text(
                    widget.deliveryLocation.addressLabel,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          ),
          actions: [
            IconButton(
              tooltip: 'Lịch sử đơn hàng',
              icon: const Icon(Icons.receipt_long_outlined),
              onPressed: _showOrdersHistory,
            ),
            IconButton(
              tooltip: 'Tạo user Cold-Start mới',
              icon: const Icon(Icons.person_add_alt_1_outlined),
              onPressed: widget.onResetUser,
            ),
          ],
        ),
        body: SafeArea(
          bottom: false,
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 720),
              child: RefreshIndicator(
                onRefresh: _loadRecommendations,
                child: CustomScrollView(
                  slivers: [
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            TextField(
                              controller: _searchController,
                              decoration: InputDecoration(
                                hintText: 'Tìm món ăn (phở, cơm gà, chay...)',
                                prefixIcon: const Icon(Icons.search),
                                suffixIcon: _searchQuery.isNotEmpty
                                    ? IconButton(
                                        icon: const Icon(Icons.clear),
                                        onPressed: () {
                                          _searchController.clear();
                                          setState(() => _searchQuery = '');
                                          _loadRecommendations();
                                        },
                                      )
                                    : null,
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(14),
                                ),
                                isDense: true,
                              ),
                              textInputAction: TextInputAction.search,
                              onSubmitted: (val) {
                                setState(() => _searchQuery = val.trim());
                                _loadRecommendations();
                              },
                            ),
                            const SizedBox(height: 10),
                            const Text(
                              'Ngữ cảnh demo (Thay đổi để kiểm chứng AI):',
                              style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(height: 6),
                            SingleChildScrollView(
                              scrollDirection: Axis.horizontal,
                              child: Row(
                                children: _mealOptions.map((opt) {
                                  final selected = _mealTime == opt.$1;
                                  return Padding(
                                    padding: const EdgeInsets.only(right: 6),
                                    child: ChoiceChip(
                                      label: Text(opt.$2),
                                      selected: selected,
                                      onSelected: (_) {
                                        setState(() => _mealTime = opt.$1);
                                        _loadRecommendations();
                                      },
                                    ),
                                  );
                                }).toList(),
                              ),
                            ),
                            const SizedBox(height: 6),
                            SingleChildScrollView(
                              scrollDirection: Axis.horizontal,
                              child: Row(
                                children: _weatherOptions.map((opt) {
                                  final selected = _weather == opt.$1;
                                  return Padding(
                                    padding: const EdgeInsets.only(right: 6),
                                    child: ChoiceChip(
                                      avatar: Icon(opt.$3, size: 16),
                                      label: Text(opt.$2),
                                      selected: selected,
                                      onSelected: (_) {
                                        setState(() => _weather = opt.$1);
                                        _loadRecommendations();
                                      },
                                    ),
                                  );
                                }).toList(),
                              ),
                            ),
                            const SizedBox(height: 10),
                            Wrap(
                              spacing: 8,
                              runSpacing: 6,
                              children: [
                                Chip(
                                  avatar: Icon(
                                    isColdStart
                                        ? Icons.ac_unit
                                        : Icons.trending_up,
                                    size: 16,
                                  ),
                                  label: Text(
                                    isColdStart
                                        ? 'Chế độ Cold-Start (CB + Context)'
                                        : 'Chế độ Warm (CF + CB + Context)',
                                    style: const TextStyle(fontSize: 12),
                                  ),
                                ),
                                if (widget.user.allergies.isNotEmpty)
                                  Chip(
                                    backgroundColor: cs.errorContainer
                                        .withValues(alpha: 0.65),
                                    avatar: Icon(
                                      Icons.verified_user_outlined,
                                      size: 16,
                                      color: cs.onErrorContainer,
                                    ),
                                    label: Text(
                                      'Đã lọc dị ứng: ${widget.user.allergies.join(", ")}',
                                      style: TextStyle(
                                        fontSize: 12,
                                        color: cs.onErrorContainer,
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                    if (_isLoading)
                      const SliverFillRemaining(
                        hasScrollBody: false,
                        child: Center(child: CircularProgressIndicator()),
                      )
                    else if (_errorMsg != null)
                      SliverFillRemaining(
                        hasScrollBody: false,
                        child: Padding(
                          padding: const EdgeInsets.all(24),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Text(_errorMsg!, textAlign: TextAlign.center),
                              const SizedBox(height: 12),
                              FilledButton(
                                onPressed: _loadRecommendations,
                                child: const Text('Thử lại'),
                              ),
                            ],
                          ),
                        ),
                      )
                    else if (recs.isEmpty)
                      SliverFillRemaining(
                        hasScrollBody: false,
                        child: Padding(
                          padding: const EdgeInsets.all(24),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              const Text(
                                'Không tìm thấy quán nào phù hợp trong bán kính hiện tại.',
                                textAlign: TextAlign.center,
                              ),
                              const SizedBox(height: 12),
                              FilledButton.tonalIcon(
                                onPressed: _openLocationPicker,
                                icon: const Icon(Icons.map_outlined),
                                label: const Text('Đổi vị trí / Mở rộng bán kính'),
                              ),
                            ],
                          ),
                        ),
                      )
                    else
                      SliverPadding(
                        padding: EdgeInsets.fromLTRB(
                          16,
                          4,
                          16,
                          _cartCount > 0 ? 96 : 24,
                        ),
                        sliver: SliverList.builder(
                          itemCount: recs.length,
                          itemBuilder: (context, index) {
                            final rec = recs[index];
                            final inCartQty = _cart[rec.item.id]?.quantity ?? 0;
                            final isExpanded =
                                _expandedScores.contains(rec.item.id);
                            final sb = rec.scoreBreakdown;

                            return Card(
                              margin: const EdgeInsets.only(bottom: 12),
                              child: InkWell(
                                borderRadius: BorderRadius.circular(12),
                                onTap: () => _showDishDetail(rec),
                                child: Padding(
                                  padding: const EdgeInsets.all(14),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          CircleAvatar(
                                            backgroundColor:
                                                cs.primaryContainer,
                                            child: Text(
                                              '#${index + 1}',
                                              style: TextStyle(
                                                color: cs.onPrimaryContainer,
                                                fontWeight: FontWeight.bold,
                                                fontSize: 13,
                                              ),
                                            ),
                                          ),
                                          const SizedBox(width: 12),
                                          Expanded(
                                            child: Column(
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.start,
                                              children: [
                                                Text(
                                                  rec.item.name,
                                                  style: const TextStyle(
                                                    fontWeight: FontWeight.w700,
                                                    fontSize: 15.5,
                                                  ),
                                                ),
                                                const SizedBox(height: 2),
                                                Text(
                                                  '${rec.restaurant.name} • ${rec.restaurant.distanceKm} km • ${rec.item.rating}★ • ${rec.item.calories} kcal',
                                                  style: TextStyle(
                                                    fontSize: 12.5,
                                                    color: cs.onSurfaceVariant,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                          Text(
                                            formatVnd(rec.item.price),
                                            style: TextStyle(
                                              fontWeight: FontWeight.bold,
                                              fontSize: 15,
                                              color: cs.primary,
                                            ),
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 10),
                                      Container(
                                        width: double.infinity,
                                        padding: const EdgeInsets.symmetric(
                                            horizontal: 10, vertical: 7),
                                        decoration: BoxDecoration(
                                          color: cs.secondaryContainer
                                              .withValues(alpha: 0.5),
                                          borderRadius:
                                              BorderRadius.circular(8),
                                        ),
                                        child: Row(
                                          children: [
                                            Icon(Icons.lightbulb_outline,
                                                size: 16, color: cs.primary),
                                            const SizedBox(width: 6),
                                            Expanded(
                                              child: Text(
                                                rec.reason,
                                                style: const TextStyle(
                                                  fontSize: 12.5,
                                                  fontWeight: FontWeight.w500,
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      const SizedBox(height: 8),
                                      Row(
                                        children: [
                                          TextButton.icon(
                                            onPressed: () {
                                              setState(() {
                                                if (isExpanded) {
                                                  _expandedScores
                                                      .remove(rec.item.id);
                                                } else {
                                                  _expandedScores
                                                      .add(rec.item.id);
                                                }
                                              });
                                            },
                                            icon: Icon(
                                              isExpanded
                                                  ? Icons.expand_less
                                                  : Icons.analytics_outlined,
                                              size: 16,
                                            ),
                                            label: Text(
                                              'Điểm AI: ${sb.finalScore.toStringAsFixed(3)}',
                                              style:
                                                  const TextStyle(fontSize: 12),
                                            ),
                                          ),
                                          const Spacer(),
                                          if (inCartQty > 0) ...[
                                            IconButton(
                                              onPressed: () =>
                                                  _updateCart(rec.item, -1),
                                              icon: const Icon(
                                                  Icons.remove_circle_outline),
                                            ),
                                            Text(
                                              '$inCartQty',
                                              style: const TextStyle(
                                                  fontWeight: FontWeight.bold),
                                            ),
                                            IconButton(
                                              onPressed: () =>
                                                  _updateCart(rec.item, 1),
                                              icon: const Icon(
                                                  Icons.add_circle_outline),
                                            ),
                                          ] else
                                            FilledButton.tonalIcon(
                                              onPressed: () =>
                                                  _updateCart(rec.item, 1),
                                              icon: const Icon(Icons.add,
                                                  size: 18),
                                              label: const Text('Thêm'),
                                            ),
                                        ],
                                      ),
                                      if (isExpanded)
                                        Padding(
                                          padding:
                                              const EdgeInsets.only(top: 4),
                                          child: Text(
                                            'CF: ${sb.cfScore.toStringAsFixed(3)} | '
                                            'CB: ${sb.cbScore.toStringAsFixed(3)} | '
                                            'Context: ${sb.contextScore.toStringAsFixed(3)} | '
                                            'Pop: ${sb.popScore.toStringAsFixed(3)}',
                                            style: TextStyle(
                                              fontSize: 11.5,
                                              color: cs.onSurfaceVariant,
                                            ),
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
            ),
          ),
        ),
        bottomNavigationBar: _cartCount > 0
            ? SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 6, 16, 12),
                  child: FilledButton.icon(
                    onPressed: _openCart,
                    icon: const Icon(Icons.shopping_cart_checkout),
                    label: Text(
                      'Giỏ hàng ($_cartCount món) • ${formatVnd(_cartTotal)}',
                    ),
                    style: FilledButton.styleFrom(
                      minimumSize: const Size.fromHeight(50),
                    ),
                  ),
                ),
              )
            : null,
      ),
    );
  }
}
