import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Saves a user-selected area locally.
/// It never requests GPS or location permission.
class MerchantLocationPreferences extends StatefulWidget {
  const MerchantLocationPreferences({super.key});

  @override
  State<MerchantLocationPreferences> createState() =>
      _MerchantLocationPreferencesState();
}

class _MerchantLocationPreferencesState
    extends State<MerchantLocationPreferences> {
  static const _governorateKey = 'sa7bi_merchant_governorate';
  static const _cityKey = 'sa7bi_merchant_city';
  static const _districtKey = 'sa7bi_merchant_district';

  static const List<String> _governorates = [
    'القاهرة',
    'الجيزة',
    'الإسكندرية',
    'القليوبية',
    'الدقهلية',
    'الشرقية',
    'البحر الأحمر',
    'البحيرة',
    'الفيوم',
    'الغربية',
    'الإسماعيلية',
    'المنوفية',
    'المنيا',
    'الوادي الجديد',
    'السويس',
    'أسوان',
    'أسيوط',
    'بني سويف',
    'بورسعيد',
    'دمياط',
    'جنوب سيناء',
    'كفر الشيخ',
    'مطروح',
    'الأقصر',
    'قنا',
    'شمال سيناء',
    'سوهاج',
  ];

  final _cityController = TextEditingController();
  final _districtController = TextEditingController();

  String? _governorate;
  bool _loading = true;
  bool _saving = false;
  bool _saved = false;

  @override
  void initState() {
    super.initState();
    _loadSavedLocation();
  }

  Future<void> _loadSavedLocation() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (!mounted) return;

      final savedGovernorate = prefs.getString(_governorateKey);

      setState(() {
        _governorate = _governorates.contains(savedGovernorate)
            ? savedGovernorate
            : null;
        _cityController.text = prefs.getString(_cityKey) ?? '';
        _districtController.text =
            prefs.getString(_districtKey) ?? '';
        _loading = false;
      });
    } catch (_) {
      if (mounted) {
        setState(() => _loading = false);
      }
    }
  }

  Future<void> _saveLocation() async {
    final governorate = _governorate;
    final city = _cityController.text.trim();
    final district = _districtController.text.trim();

    if (governorate == null || city.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('اختر المحافظة واكتب المدينة أولًا.'),
        ),
      );
      return;
    }

    setState(() {
      _saving = true;
      _saved = false;
    });

    try {
      final prefs = await SharedPreferences.getInstance();

      await prefs.setString(_governorateKey, governorate);
      await prefs.setString(_cityKey, city);
      await prefs.setString(_districtKey, district);

      if (!mounted) return;

      setState(() => _saved = true);

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('تم حفظ منطقتك على هذا الجهاز.'),
        ),
      );
    } catch (_) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('تعذر حفظ المنطقة. حاول مرة أخرى.'),
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _saving = false);
      }
    }
  }

  InputDecoration _decoration(String label, IconData icon) {
    return InputDecoration(
      labelText: label,
      prefixIcon: Icon(
        icon,
        color: const Color(0xFFFFD76A),
      ),
      labelStyle: const TextStyle(color: Colors.white60),
      filled: true,
      fillColor: const Color(0xFF0D1119),
      contentPadding: const EdgeInsets.symmetric(
        horizontal: 12,
        vertical: 13,
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(13),
        borderSide: BorderSide(
          color: Colors.white.withValues(alpha: 0.10),
        ),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(13),
        borderSide: const BorderSide(
          color: Color(0xFFFFD76A),
        ),
      ),
    );
  }

  @override
  void dispose() {
    _cityController.dispose();
    _districtController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFF151923),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: const Color(0xFFFFD76A)
              .withValues(alpha: 0.22),
        ),
      ),
      child: _loading
          ? const Center(
              child: Padding(
                padding: EdgeInsets.all(12),
                child: CircularProgressIndicator(
                  color: Color(0xFFFFD76A),
                ),
              ),
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Row(
                  children: [
                    Icon(
                      Icons.location_on_outlined,
                      color: Color(0xFFFFD76A),
                    ),
                    SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'حدد منطقتك يدويًا',
                        style: TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w900,
                          fontSize: 15,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 7),
                const Text(
                  'يُحفظ الاختيار على جهازك لاستخدامه عند إضافة مصدر عروض موثوق. لا نستخدم موقعك الحالي.',
                  style: TextStyle(
                    color: Colors.white60,
                    fontSize: 11,
                    height: 1.6,
                  ),
                ),
                const SizedBox(height: 13),
                DropdownButtonFormField<String>(
                  value: _governorate,
                  dropdownColor: const Color(0xFF202532),
                  style: const TextStyle(color: Colors.white),
                  decoration: _decoration(
                    'المحافظة',
                    Icons.map_outlined,
                  ),
                  items: _governorates.map((name) {
                    return DropdownMenuItem<String>(
                      value: name,
                      child: Text(name),
                    );
                  }).toList(),
                  onChanged: (value) {
                    setState(() {
                      _governorate = value;
                      _saved = false;
                    });
                  },
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _cityController,
                  style: const TextStyle(color: Colors.white),
                  textInputAction: TextInputAction.next,
                  onChanged: (_) {
                    setState(() => _saved = false);
                  },
                  decoration: _decoration(
                    'المدينة أو المركز',
                    Icons.location_city_outlined,
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _districtController,
                  style: const TextStyle(color: Colors.white),
                  textInputAction: TextInputAction.done,
                  onChanged: (_) {
                    setState(() => _saved = false);
                  },
                  decoration: _decoration(
                    'الحي أو المنطقة (اختياري)',
                    Icons.place_outlined,
                  ),
                ),
                const SizedBox(height: 12),
                SizedBox(
                  height: 46,
                  child: ElevatedButton.icon(
                    onPressed: _saving ? null : _saveLocation,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFFFFD76A),
                      foregroundColor: const Color(0xFF171717),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    icon: _saving
                        ? const SizedBox(
                            width: 17,
                            height: 17,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Color(0xFF171717),
                            ),
                          )
                        : const Icon(
                            Icons.save_outlined,
                            size: 19,
                          ),
                    label: Text(
                      _saving ? 'جارٍ الحفظ...' : 'حفظ المنطقة',
                      style: const TextStyle(
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ),
                ),
                if (_saved) ...[
                  const SizedBox(height: 8),
                  const Text(
                    'منطقتك محفوظة على هذا الجهاز.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: Color(0xFF80CBC4),
                      fontSize: 11,
                    ),
                  ),
                ],
              ],
            ),
    );
  }
}
