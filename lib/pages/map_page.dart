// Langkah 5 — Halaman Peta
// - _getPosition() mengikuti alur izin yang disarankan geolocator:
//   cek GPS aktif, cek izin, minta izin, lalu baca lokasi.
// - RichAttributionWidget menampilkan kredit "OpenStreetMap contributors"
//   yang WAJIB dicantumkan saat memakai peta OpenStreetMap.
// - Server tile OpenStreetMap hanya untuk belajar (pemakaian ringan),
//   bukan untuk aplikasi produksi.
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';

import '../models/location_model.dart';
import '../services/api_service.dart';

enum _FoodCategory {
  makananBerat(
    label: 'Makanan Berat',
    icon: Icons.restaurant,
    color: Colors.orange,
    bgColor: Color(0xFFFFF3E0),
  ),
  minumanKafe(
    label: 'Minuman & Kafe',
    icon: Icons.local_cafe,
    color: Colors.brown,
    bgColor: Color(0xFFEFEBE9),
  ),
  jajananSnack(
    label: 'Jajanan & Snack',
    icon: Icons.fastfood,
    color: Colors.redAccent,
    bgColor: Color(0xFFFFEBEE),
  ),
  lainnya(
    label: 'Lainnya',
    icon: Icons.storefront,
    color: Colors.teal,
    bgColor: Color(0xFFE0F2F1),
  );

  const _FoodCategory({
    required this.label,
    required this.icon,
    required this.color,
    required this.bgColor,
  });

  final String label;
  final IconData icon;
  final Color color;
  final Color bgColor;

  static const _drinkKeywords = [
    'kopi',
    'kafe',
    'cafe',
    'coffee',
    'teh',
    'boba',
    'jus',
    'minum',
    'matcha',
    'latte',
    'es ',
  ];
  static const _snackKeywords = [
    'martabak',
    'seblak',
    'cilok',
    'batagor',
    'siomay',
    'gorengan',
    'roti',
    'kue',
    'snack',
    'jajan',
    'pisang',
    'dimsum',
  ];

  /// Menentukan kategori dari tag `[Kategori]` di awal deskripsi,
  /// atau fallback dari kata kunci nama/deskripsi untuk data tanpa tag.
  static ({_FoodCategory category, String cleanDescription}) parse(
    LocationModel loc,
  ) {
    final raw = loc.description.trim();
    for (final cat in _FoodCategory.values) {
      final tag = '[${cat.label}]';
      if (raw.toLowerCase().startsWith(tag.toLowerCase())) {
        return (
          category: cat,
          cleanDescription: raw.substring(tag.length).trim(),
        );
      }
    }

    final text = '${loc.name} $raw'.toLowerCase();
    if (_drinkKeywords.any(text.contains)) {
      return (category: minumanKafe, cleanDescription: raw);
    }
    if (_snackKeywords.any(text.contains)) {
      return (category: jajananSnack, cleanDescription: raw);
    }
    return (category: makananBerat, cleanDescription: raw);
  }
}

class MapPage extends StatefulWidget {
  const MapPage({super.key});

  @override
  State<MapPage> createState() => _MapPageState();
}

class _MapPageState extends State<MapPage> {
  final ApiService _apiService = ApiService();
  final MapController _mapController = MapController();

  // Titik awal peta diarahkan ke Kampus 3 UAD (Jl. Prof. Dr. Soepomo, Janturan).
  static const LatLng _initialCenter = LatLng(-7.8085283, 110.3897006);

  List<LocationModel> _locations = [];

  bool _isPicking = false; // sedang mode "Pilih di Peta"?
  LatLng? _pickedPoint; // posisi marker sementara

  @override
  void initState() {
    super.initState();
    _fetchLocations();
  }

  void _showMessage(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> _fetchLocations() async {
    try {
      final data = await _apiService.getLocations();
      if (!mounted) return;
      setState(() => _locations = data);
    } catch (e) {
      if (!mounted) return;
      _showMessage('Error: $e');
    }
  }

  // Alur izin GPS yang disarankan geolocator
  Future<Position?> _getPosition() async {
    if (!await Geolocator.isLocationServiceEnabled()) {
      _showMessage('Aktifkan GPS terlebih dahulu.');
      return null;
    }
    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }
    if (permission == LocationPermission.denied) {
      _showMessage('Izin lokasi ditolak.');
      return null;
    }
    if (permission == LocationPermission.deniedForever) {
      _showMessage('Izin lokasi diblokir. Buka pengaturan aplikasi.');
      await Geolocator.openAppSettings();
      return null;
    }
    return Geolocator.getCurrentPosition(
      locationSettings: const LocationSettings(accuracy: LocationAccuracy.high),
    );
  }

  Future<void> _moveToMyLocation() async {
    final position = await _getPosition();
    if (position == null || !mounted) return;
    _mapController.move(LatLng(position.latitude, position.longitude), 16);
    _showMessage('Peta diarahkan ke lokasi Anda.');
  }

  // Memunculkan pilihan metode penentuan lokasi: GPS atau Pilih di Peta.
  Future<void> _addRecommendation() async {
    final choice = await showModalBottomSheet<String>(
      context: context,
      builder: (sheetContext) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Padding(
              padding: EdgeInsets.fromLTRB(16, 16, 16, 8),
              child: Text(
                'Pilih Cara Menandai Lokasi',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
              ),
            ),
            ListTile(
              leading: const Icon(Icons.my_location, color: Colors.orange),
              title: const Text('Gunakan GPS'),
              subtitle: const Text('Pakai posisi perangkat saat ini'),
              onTap: () => Navigator.pop(sheetContext, 'gps'),
            ),
            ListTile(
              leading: const Icon(Icons.pin_drop, color: Colors.red),
              title: const Text('Pilih di Peta'),
              subtitle: const Text('Ketuk titik lokasi langsung di peta'),
              onTap: () => Navigator.pop(sheetContext, 'map'),
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
    if (!mounted || choice == null) return;

    if (choice == 'gps') {
      final position = await _getPosition();
      if (position == null || !mounted) return;
      await _saveRecommendation(LatLng(position.latitude, position.longitude));
    } else if (choice == 'map') {
      setState(() {
        _isPicking = true;
        _pickedPoint = _mapController.camera.center;
      });
    }
  }

  Future<void> _confirmPickedPoint() async {
    final point = _pickedPoint;
    if (point == null) return;
    setState(() {
      _isPicking = false;
      _pickedPoint = null;
    });
    await _saveRecommendation(point);
  }

  void _cancelPicking() {
    setState(() {
      _isPicking = false;
      _pickedPoint = null;
    });
  }

  Future<void> _saveRecommendation(LatLng point) async {
    final result =
        await showModalBottomSheet<({String name, String description})>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => const _RecommendationFormSheet(),
    );
    if (result == null) return;

    final success = await _apiService.addLocation(LocationModel(
      id: '',
      name: result.name,
      description: result.description,
      latitude: point.latitude,
      longitude: point.longitude,
    ));
    if (!mounted) return;
    if (success) {
      await _fetchLocations();
      _mapController.move(point, 16);
      _showMessage('Rekomendasi berhasil disimpan!');
    } else {
      _showMessage('Gagal menyimpan data.');
    }
  }

  void _showDetail(LocationModel loc) {
    final parsed = _FoodCategory.parse(loc);
    final category = parsed.category;
    final description = parsed.cleanDescription;
    showModalBottomSheet<void>(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (sheetContext) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  CircleAvatar(
                    backgroundColor: category.bgColor,
                    child: Icon(category.icon, color: category.color),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          loc.name,
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: category.bgColor,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Text(
                            category.label,
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: category.color,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              const Text(
                'Deskripsi',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: Colors.black54,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                description.isEmpty ? 'Belum ada deskripsi.' : description,
                style: TextStyle(
                  fontSize: 14,
                  color: description.isEmpty ? Colors.black45 : Colors.black87,
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  const Icon(
                    Icons.location_on_outlined,
                    size: 16,
                    color: Colors.black54,
                  ),
                  const SizedBox(width: 4),
                  Text(
                    '${loc.latitude.toStringAsFixed(5)}, ${loc.longitude.toStringAsFixed(5)}',
                    style: const TextStyle(fontSize: 12, color: Colors.black54),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Align(
                alignment: Alignment.centerRight,
                child: FilledButton(
                  onPressed: () => Navigator.pop(sheetContext),
                  child: const Text('Tutup'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Marker _buildMarker(LocationModel loc) {
    final category = _FoodCategory.parse(loc).category;
    return Marker(
      point: LatLng(loc.latitude, loc.longitude),
      width: 100,
      height: 80,
      child: GestureDetector(
        onTap: _isPicking ? null : () => _showDetail(loc),
        child: Column(
          children: [
            Icon(category.icon, color: category.color, size: 35),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(8),
                boxShadow: const [BoxShadow(blurRadius: 3, color: Colors.black26)],
              ),
              child: Text(
                loc.name,
                style: const TextStyle(fontSize: 10, fontWeight: FontWeight.bold),
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('KulinerHunt'),
        actions: [
          IconButton(
            icon: const Icon(Icons.my_location),
            tooltip: 'Lokasi Saya',
            onPressed: _moveToMyLocation,
          ),
          IconButton(
            icon: const Icon(Icons.refresh),
            tooltip: 'Muat Ulang',
            onPressed: _fetchLocations,
          ),
        ],
      ),
      body: Stack(
        children: [
          FlutterMap(
            mapController: _mapController,
            options: MapOptions(
              initialCenter: _initialCenter,
              initialZoom: 16,
              onTap: (tapPosition, point) {
                if (_isPicking) setState(() => _pickedPoint = point);
              },
            ),
            children: [
              TileLayer(
                urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                userAgentPackageName: 'com.example.kuliner_hunt',
              ),
              MarkerLayer(markers: _locations.map(_buildMarker).toList()),
              if (_isPicking && _pickedPoint != null)
                MarkerLayer(
                  markers: [
                    Marker(
                      point: _pickedPoint!,
                      width: 48,
                      height: 48,
                      alignment: Alignment.topCenter,
                      child: const Icon(
                        Icons.location_pin,
                        color: Colors.red,
                        size: 48,
                      ),
                    ),
                  ],
                ),
              RichAttributionWidget(
                attributions: [
                  TextSourceAttribution('OpenStreetMap contributors'),
                ],
              ),
            ],
          ),
          if (_isPicking)
            Positioned(
              top: 12,
              left: 16,
              right: 16,
              child: IgnorePointer(
                child: Center(
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.black87,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: const Text(
                      'Ketuk peta untuk memindahkan pin, lalu tekan Simpan Titik Ini',
                      style: TextStyle(color: Colors.white, fontSize: 12),
                      textAlign: TextAlign.center,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
      floatingActionButton: _isPicking
          ? Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                FloatingActionButton.extended(
                  heroTag: 'cancel_pick',
                  onPressed: _cancelPicking,
                  backgroundColor: Colors.grey.shade700,
                  foregroundColor: Colors.white,
                  icon: const Icon(Icons.close),
                  label: const Text('Batal'),
                ),
                const SizedBox(width: 12),
                FloatingActionButton.extended(
                  heroTag: 'confirm_pick',
                  onPressed:
                      _pickedPoint == null ? null : _confirmPickedPoint,
                  icon: const Icon(Icons.check),
                  label: const Text('Simpan Titik Ini'),
                ),
              ],
            )
          : FloatingActionButton.extended(
              heroTag: 'add_location',
              onPressed: _addRecommendation,
              icon: const Icon(Icons.add_location_alt),
              label: const Text('Rekomendasiin!'),
            ),
    );
  }
}

class _RecommendationFormSheet extends StatefulWidget {
  const _RecommendationFormSheet();

  @override
  State<_RecommendationFormSheet> createState() =>
      _RecommendationFormSheetState();
}

class _RecommendationFormSheetState extends State<_RecommendationFormSheet> {
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _descController = TextEditingController();
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  _FoodCategory _selectedCategory = _FoodCategory.makananBerat;

  @override
  void dispose() {
    _nameController.dispose();
    _descController.dispose();
    super.dispose();
  }

  void _submit() {
    if (_formKey.currentState?.validate() != true) return;
    final rawDesc = _descController.text.trim();
    final tag = '[${_selectedCategory.label}]';
    final taggedDesc = rawDesc.isEmpty ? tag : '$tag $rawDesc';
    Navigator.pop(
      context,
      (
        name: _nameController.text.trim(),
        description: taggedDesc,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(
        20,
        16,
        20,
        MediaQuery.of(context).viewInsets.bottom + 20,
      ),
      child: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'Rekomendasi Kuliner',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 12),
              const Text(
                'Jenis Makanan / Tempat',
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 6),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: _FoodCategory.values.map((category) {
                  final isSelected = category == _selectedCategory;
                  return ChoiceChip(
                    avatar: Icon(
                      category.icon,
                      size: 16,
                      color: isSelected ? Colors.white : category.color,
                    ),
                    label: Text(category.label),
                    selected: isSelected,
                    selectedColor: category.color,
                    labelStyle: TextStyle(
                      fontSize: 12,
                      color: isSelected ? Colors.white : Colors.black87,
                    ),
                    onSelected: (_) =>
                        setState(() => _selectedCategory = category),
                  );
                }).toList(),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _nameController,
                textInputAction: TextInputAction.next,
                decoration: const InputDecoration(
                  hintText: 'Misal: Nasi Goreng Pak Kumis',
                  labelText: 'Nama Tempat / Menu',
                  prefixIcon: Icon(Icons.fastfood, color: Colors.orange),
                  border: OutlineInputBorder(),
                ),
                validator: (value) {
                  if (value == null || value.trim().isEmpty) {
                    return 'Nama tempat wajib diisi';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _descController,
                maxLines: 2,
                decoration: const InputDecoration(
                  hintText: 'Misal: Menu andalan, kisaran harga Rp 15.000',
                  labelText: 'Deskripsi',
                  prefixIcon: Icon(Icons.description, color: Colors.orange),
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 16),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                    onPressed: () => Navigator.pop(context),
                    child: const Text('Batal'),
                  ),
                  const SizedBox(width: 8),
                  FilledButton(
                    onPressed: _submit,
                    child: const Text('Simpan'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
