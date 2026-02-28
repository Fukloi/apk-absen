import 'dart:convert'; // Tambahan untuk Base64
import 'package:flutter/foundation.dart' show kIsWeb; // Tambahan untuk deteksi Web
import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:geocoding/geocoding.dart';
import 'package:intl/intl.dart';

class AbsenCameraPage extends StatefulWidget {
  const AbsenCameraPage({super.key});

  @override
  State<AbsenCameraPage> createState() => _AbsenCameraPageState();
}

class _AbsenCameraPageState extends State<AbsenCameraPage> {
  CameraController? _controller;
  bool isLoading = true;
  String address = "Mencari lokasi...";
  String latLong = "-, -";
  String dateTime = "";

  @override
  void initState() {
    super.initState();
    _initCameraAndLocation();
  }

  Future<void> _initCameraAndLocation() async {
    try {
      final cameras = await availableCameras();
      if (cameras.isEmpty) throw Exception("Kamera tidak ditemukan");
      
      final firstCamera = cameras.firstWhere(
        (camera) => camera.lensDirection == CameraLensDirection.front,
        orElse: () => cameras.first,
      );

      _controller = CameraController(firstCamera, ResolutionPreset.medium, enableAudio: false);
      await _controller!.initialize();
      await _getCurrentLocation();
      
      if (mounted) {
        setState(() {
          dateTime = DateFormat('dd MMM yyyy HH:mm:ss').format(DateTime.now());
          isLoading = false;
        });
      }
    } catch (e) {
      debugPrint("Error: $e");
      if (mounted) setState(() { isLoading = false; address = "Gagal memuat: ${e.toString()}"; });
    }
  }

  Future<void> _getCurrentLocation() async {
    bool serviceEnabled;
    LocationPermission permission;

    serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) {
      if (mounted) setState(() => address = "GPS Mati. Hidupkan GPS.");
      return;
    }

    permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
      if (permission == LocationPermission.denied) {
        if (mounted) setState(() => address = "Izin lokasi ditolak.");
        return;
      }
    }

    Position position = await Geolocator.getCurrentPosition(desiredAccuracy: LocationAccuracy.high);

    if (mounted) {
      setState(() {
        latLong = "Lat: ${position.latitude.toStringAsFixed(5)}, Long: ${position.longitude.toStringAsFixed(5)}";
      });
    }

    try {
      List<Placemark> placemarks = await placemarkFromCoordinates(position.latitude, position.longitude);
      Placemark place = placemarks[0];
      if (mounted) {
        setState(() {
          address = "${place.street}, ${place.subLocality}, ${place.locality}";
        });
      }
    } catch (e) {
      if (mounted) setState(() => address = "Alamat tidak ditemukan (Cek Koneksi).");
    }
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: isLoading
          ? const Center(child: CircularProgressIndicator(color: Colors.white))
          : Stack(
              children: [
                SizedBox(height: double.infinity, width: double.infinity, child: CameraPreview(_controller!)),
                Positioned(
                  bottom: 0, left: 0, right: 0,
                  child: Container(
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(color: Colors.black.withOpacity(0.6), borderRadius: const BorderRadius.vertical(top: Radius.circular(20))),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const Icon(Icons.location_on, color: Colors.indigoAccent, size: 40),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text("Lokasi Terkini", style: TextStyle(color: Colors.indigoAccent, fontWeight: FontWeight.bold)),
                                  Text(address, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontSize: 13)),
                                  Text("$latLong\n$dateTime", style: const TextStyle(color: Colors.white70, fontSize: 11)),
                                ],
                              ),
                            )
                          ],
                        ),
                        const SizedBox(height: 20),
                        SizedBox(
                          width: double.infinity,
                          child: ElevatedButton.icon(
                            style: ElevatedButton.styleFrom(backgroundColor: Colors.amber, foregroundColor: Colors.black, padding: const EdgeInsets.symmetric(vertical: 12)),
                            onPressed: () async {
                              try {
                                final image = await _controller!.takePicture();
                                if (!context.mounted) return;

                                // --- PERBAIKAN: Konversi Base64 jika di Web ---
                                String finalPath = image.path;
                                if (kIsWeb) {
                                  final bytes = await image.readAsBytes();
                                  finalPath = base64Encode(bytes); 
                                }

                                Navigator.pop(context, {
                                  "address": address,
                                  "imagePath": finalPath,
                                });
                              } catch (e) {
                                debugPrint("Error foto: $e");
                              }
                            },
                            icon: const Icon(Icons.camera_alt),
                            label: const Text("AMBIL FOTO & ABSEN"),
                          ),
                        )
                      ],
                    ),
                  ),
                ),
                Positioned(
                  top: 40, left: 10,
                  child: CircleAvatar(
                    backgroundColor: Colors.black45,
                    child: IconButton(icon: const Icon(Icons.arrow_back, color: Colors.white), onPressed: () => Navigator.pop(context)),
                  ),
                ),
              ],
            ),
    );
  }
}