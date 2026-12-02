import 'package:flutter/material.dart';

import '../models/poc_models.dart';
import '../services/api_client.dart';

class OnboardingScreen extends StatefulWidget {
  final ApiClient apiClient;
  final void Function(UserProfile user) onCompleted;

  const OnboardingScreen({
    super.key,
    required this.apiClient,
    required this.onCompleted,
  });

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final _nameController = TextEditingController(text: 'Nguyễn Văn An');
  final Set<String> _selectedDishTypes = {'món_nước'};
  final Set<String> _selectedTastes = {'thanh_đạm'};
  final Set<String> _selectedAllergies = {'hải_sản'};
  double _budget = 55000;
  bool _isSubmitting = false;
  String? _errorMsg;

  static const _dishTypeOptions = <(String, String)>[
    ('món_nước', 'Món nước (Phở, Bún, Lẩu)'),
    ('cơm', 'Cơm'),
    ('nướng', 'Món nướng'),
    ('chiên_rán', 'Chiên rán'),
    ('healthy', 'Healthy ít dầu'),
    ('chay', 'Món chay'),
    ('đồ_uống', 'Đồ uống'),
  ];

  static const _tasteOptions = <(String, String)>[
    ('thanh_đạm', 'Thanh đạm'),
    ('đậm_đà', 'Đậm đà'),
    ('cay', 'Vị cay'),
    ('ngọt', 'Vị ngọt'),
    ('chua', 'Chua dịu'),
  ];

  static const _allergyOptions = <(String, String)>[
    ('hải_sản', 'Hải sản'),
    ('đậu_phộng', 'Đậu phộng / Lạc'),
    ('sữa', 'Sữa & phô mai'),
    ('trứng', 'Trứng'),
    ('đậu_nành', 'Đậu nành'),
    ('gluten', 'Gluten'),
  ];

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final name = _nameController.text.trim();
    if (name.isEmpty) {
      setState(() => _errorMsg = 'Vui lòng nhập tên hiển thị.');
      return;
    }

    setState(() {
      _isSubmitting = true;
      _errorMsg = null;
    });

    try {
      final combinedPrefs = {..._selectedDishTypes, ..._selectedTastes}.toList();
      final user = await widget.apiClient.createOnboarding(
        name: name,
        preferredFlavors: combinedPrefs,
        allergies: _selectedAllergies.toList(),
        budgetAvg: _budget.round(),
      );
      if (!mounted) return;
      widget.onCompleted(user);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMsg =
            'Không kết nối được Backend (${widget.apiClient.baseUrl}).\nChi tiết: $e';
      });
    } finally {
      if (mounted) {
        setState(() => _isSubmitting = false);
      }
    }
  }

  Future<void> _editServerUrl() async {
    final ctrl = TextEditingController(text: widget.apiClient.baseUrl);
    final updated = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Cấu hình địa chỉ Backend API'),
        content: TextField(
          controller: ctrl,
          decoration: const InputDecoration(
            labelText: 'Base URL',
            hintText: 'http://10.0.2.2:8000',
            helperText: 'Emulator: http://10.0.2.2:8000 | Máy thật: IP LAN',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Hủy'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, ctrl.text.trim()),
            child: const Text('Lưu'),
          ),
        ],
      ),
    );
    if (updated != null && updated.isNotEmpty) {
      setState(() {
        widget.apiClient.baseUrl = updated;
        _errorMsg = null;
      });
    }
  }

  Widget _buildChipGroup({
    required List<(String, String)> options,
    required Set<String> selectedSet,
    Color? selectedColor,
    Color? checkmarkColor,
  }) {
    return Wrap(
      spacing: 8,
      runSpacing: 6,
      children: options.map((opt) {
        final selected = selectedSet.contains(opt.$1);
        return FilterChip(
          label: Text(opt.$2),
          selected: selected,
          selectedColor: selectedColor,
          checkmarkColor: checkmarkColor,
          onSelected: (val) {
            setState(() {
              if (val) {
                selectedSet.add(opt.$1);
              } else {
                selectedSet.remove(opt.$1);
              }
            });
          },
        );
      }).toList(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Bước 1/2: Hồ sơ Khẩu vị'),
        actions: [
          IconButton(
            tooltip: 'Cấu hình Server URL',
            icon: const Icon(Icons.settings_ethernet),
            onPressed: _editServerUrl,
          ),
        ],
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 680),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
              children: [
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: cs.primaryContainer.withValues(alpha: 0.45),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.auto_awesome, color: cs.primary),
                      const SizedBox(width: 12),
                      const Expanded(
                        child: Text(
                          'Bước 1 giải quyết Cold-Start & lọc dị ứng. Bước 2 bạn sẽ chọn vị trí giao hàng trên bản đồ để tìm quán gần bạn.',
                          style: TextStyle(fontSize: 13),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: _nameController,
                  decoration: const InputDecoration(
                    labelText: 'Tên người dùng demo',
                    border: OutlineInputBorder(),
                    prefixIcon: Icon(Icons.person_outline),
                  ),
                ),
                const SizedBox(height: 18),
                Text(
                  'Ngân sách trung bình / món: ${formatVnd(_budget.round())}',
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                Slider(
                  value: _budget,
                  min: 30000,
                  max: 120000,
                  divisions: 18,
                  label: formatVnd(_budget.round()),
                  onChanged: (v) => setState(() => _budget = v),
                ),
                const SizedBox(height: 10),
                const Text(
                  '1. Loại món bạn hay ăn',
                  style: TextStyle(fontWeight: FontWeight.w600, fontSize: 15),
                ),
                const SizedBox(height: 2),
                Text(
                  'Có thể chọn nhiều nhóm — hệ thống gợi ý đa dạng các món thuộc những nhóm bạn thích (không bắt buộc 1 món thỏa mãn tất cả).',
                  style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant),
                ),
                const SizedBox(height: 8),
                _buildChipGroup(
                  options: _dishTypeOptions,
                  selectedSet: _selectedDishTypes,
                ),
                const SizedBox(height: 16),
                const Text(
                  '2. Khẩu vị ưa thích',
                  style: TextStyle(fontWeight: FontWeight.w600, fontSize: 15),
                ),
                const SizedBox(height: 8),
                _buildChipGroup(
                  options: _tasteOptions,
                  selectedSet: _selectedTastes,
                ),
                const SizedBox(height: 18),
                const Text(
                  '3. Thành phần dị ứng / kiêng (Lọc cứng 100%)',
                  style: TextStyle(fontWeight: FontWeight.w600, fontSize: 15),
                ),
                const SizedBox(height: 8),
                _buildChipGroup(
                  options: _allergyOptions,
                  selectedSet: _selectedAllergies,
                  selectedColor: cs.errorContainer,
                  checkmarkColor: cs.onErrorContainer,
                ),
                if (_errorMsg != null) ...[
                  const SizedBox(height: 16),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: cs.errorContainer,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      _errorMsg!,
                      style: TextStyle(color: cs.onErrorContainer, fontSize: 13),
                    ),
                  ),
                ],
                const SizedBox(height: 24),
                FilledButton.icon(
                  onPressed: _isSubmitting ? null : _submit,
                  icon: _isSubmitting
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.location_on_outlined),
                  label: Text(
                    _isSubmitting
                        ? 'Đang tạo hồ sơ...'
                        : 'Tiếp tục: Chọn vị trí giao hàng',
                  ),
                  style: FilledButton.styleFrom(
                    minimumSize: const Size.fromHeight(50),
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
