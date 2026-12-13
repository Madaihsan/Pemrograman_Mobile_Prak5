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

class MapPage extends StatefulWidget {
  const MapPage({super.key});

  @override
  State<MapPage> createState() => _MapPageState();
}

class _MapPageState extends State<MapPage> {
  final ApiService _apiService = ApiService();
  final MapController _mapController = MapController();

  // Titik awal peta diarahkan ke Kampus 3 UAD (Jl. Prof. Dr. Soepomo, Janturan).
  static const LatLng _initialCenter = LatLng(-7.8070, 110.3900);

  List<LocationModel> _locations = [];

  // TODO(Tugas 1 - wajib): Fitur "Pin Point".
  // Tambahkan state untuk mode pilih di peta, misalnya:
  //   bool _isPicking = false;   // sedang mode "Pilih di Peta"?
  //   LatLng? _pickedPoint;      // posisi marker sementara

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

  // TODO(Tugas 1 - wajib): Fitur "Pin Point".
  // Saat ini tombol tambah LANGSUNG memakai GPS. Ubah alurnya menjadi:
  //   1. Pengguna menekan tombol tambah lokasi.
  //   2. Muncul pilihan: "Gunakan GPS" atau "Pilih di Peta"
  //      (boleh pakai showModalBottomSheet / SimpleDialog).
  //   3. "Gunakan GPS"   -> alur lama: _getPosition() lalu isi form.
  //      "Pilih di Peta" -> set _isPicking = true, tampilkan marker pin
  //      sementara, pengguna mengetuk peta untuk memindahkannya,
  //      lalu menekan tombol konfirmasi -> baru isi form dan simpan.
  // Saran: pisahkan bagian "isi form + simpan" ke method sendiri,
  // misalnya _saveRecommendation(LatLng point), supaya bisa dipakai
  // oleh kedua pilihan.
  Future<void> _addRecommendation() async {
    final position = await _getPosition();
    if (position == null || !mounted) return;

    // TODO(Tugas 2 - wajib): Bottom Sheet.
    // Ganti AlertDialog di bawah dengan showModalBottomSheet agar peta tetap
    // terlihat. Tambahkan juga kolom DESKRIPSI (misal menu andalan atau
    // kisaran harga) dan kirim nilainya ke field description di bawah.
    // Petunjuk: pakai isScrollControlled: true dan padding
    // MediaQuery.of(context).viewInsets.bottom agar form tidak tertutup keyboard.
    final nameController = TextEditingController();
    final name = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Rekomendasi Kuliner'),
        content: TextField(
          controller: nameController,
          autofocus: true,
          decoration: const InputDecoration(
            hintText: 'Misal: Nasi Goreng Pak Kumis',
            labelText: 'Nama Tempat / Menu',
            icon: Icon(Icons.fastfood, color: Colors.orange),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () =>
                Navigator.pop(dialogContext, nameController.text.trim()),
            child: const Text('Simpan'),
          ),
        ],
      ),
    );
    if (name == null || name.isEmpty) return;

    final success = await _apiService.addLocation(LocationModel(
      id: '',
      name: name,
      description: '', // TODO(Tugas 2 - wajib): isi dari kolom deskripsi.
      latitude: position.latitude,
      longitude: position.longitude,
    ));
    if (!mounted) return;
    if (success) {
      await _fetchLocations();
      _mapController.move(LatLng(position.latitude, position.longitude), 16);
      _showMessage('Rekomendasi berhasil disimpan!');
    } else {
      _showMessage('Gagal menyimpan data.');
    }
  }

  // TODO(Tugas 3 - wajib): Detail tempat.
  // Saat marker diketuk, tampilkan nama dan deskripsi tempat
  // (misalnya dengan showModalBottomSheet).
  // Petunjuk: bungkus Column di dalam Marker dengan GestureDetector:
  //   child: GestureDetector(
  //     onTap: () => _showDetail(loc),
  //     child: Column(...),
  //   ),
  //
  // TODO(Nilai tambahan): ikon/warna marker berbeda per jenis makanan.
  Marker _buildMarker(LocationModel loc) {
    return Marker(
      point: LatLng(loc.latitude, loc.longitude),
      width: 100,
      height: 80,
      child: Column(
        children: [
          const Icon(Icons.restaurant, color: Colors.orange, size: 35),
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
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('KulinerHunt'),
        actions: [
          // TODO(Nilai tambahan): tombol "lokasi saya" yang memanggil
          // _getPosition() lalu _mapController.move(...) ke posisi GPS.
          IconButton(icon: const Icon(Icons.refresh), onPressed: _fetchLocations),
        ],
      ),
      body: FlutterMap(
        mapController: _mapController,
        options: MapOptions(
          initialCenter: _initialCenter,
          initialZoom: 14,
          // TODO(Tugas 1 - wajib): saat mode "Pilih di Peta", pindahkan
          // marker sementara ke titik yang diketuk:
          //   onTap: (tapPosition, point) {
          //     if (_isPicking) setState(() => _pickedPoint = point);
          //   },
        ),
        children: [
          TileLayer(
            urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
            userAgentPackageName: 'com.example.kuliner_hunt', // ganti dengan ID aplikasi
          ),
          MarkerLayer(markers: _locations.map(_buildMarker).toList()),
          // TODO(Tugas 1 - wajib): tambahkan MarkerLayer kedua untuk marker
          // sementara (ikon pin, misal Icons.location_pin warna merah) yang
          // hanya tampil jika _isPicking == true dan _pickedPoint != null.
          RichAttributionWidget(
            attributions: [TextSourceAttribution('OpenStreetMap contributors')],
          ),
        ],
      ),
      // TODO(Tugas 1 - wajib): saat mode "Pilih di Peta", ganti tombol ini
      // dengan tombol konfirmasi (misal "Simpan Titik Ini") dan tombol batal.
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _addRecommendation,
        icon: const Icon(Icons.add_location_alt),
        label: const Text('Rekomendasiin!'),
      ),
    );
  }
}
