import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';

class DatabaseHelper {
  // --- KEYS UNTUK SHARED PREFERENCES ---
  static const String keyAbsensi = 'data_absensi';
  static const String keyLibur = 'data_libur';
  
  static const String keyJamMasukAwal = 'jam_masuk_awal';
  static const String keyJamMasukAkhir = 'jam_masuk_akhir';
  static const String keyJamPulangAwal = 'jam_pulang_awal';
  static const String keyJamPulangAkhir = 'jam_pulang_akhir';

  // ==========================================
  // MANAJEMEN DATA ABSENSI & GENERATOR DUMMY
  // ==========================================

  static Future<List<Map<String, dynamic>>> getAbsensi() async {
    final prefs = await SharedPreferences.getInstance();
    final String? dataString = prefs.getString(keyAbsensi);

    // Cek apakah data sudah ada dan tidak kosong
    if (dataString != null && dataString != "[]") {
      List<dynamic> jsonList = jsonDecode(dataString);
      return jsonList.map((e) => e as Map<String, dynamic>).toList();
    }

    // JIKA DATA KOSONG: Panggil generator dummy, simpan, dan kembalikan datanya
    List<Map<String, dynamic>> dummyData = await _generateDummyData();
    await saveAbsensi(dummyData);
    return dummyData;
  }

  // Fungsi Private untuk Generate Data Dummy Dinamis
  static Future<List<Map<String, dynamic>>> _generateDummyData() async {
    List<Map<String, dynamic>> logs = [];
    
    // Ambil tahun dan bulan secara otomatis saat ini
    DateTime now = DateTime.now();
    int year = now.year;
    int month = now.month; 
    
    // Dapatkan jumlah hari akurat di bulan ini
    int daysInMonth = DateTime(year, month + 1, 0).day; 

    // Loop 50 Pegawai Dummy
    for (int i = 1; i <= 50; i++) {
      String namaPegawai = 'Pegawai Dummy $i'; 
      
      // Loop Tanggal 1 s/d hari ini di bulan tsb
      for (int d = 1; d <= daysInMonth; d++) {
        DateTime date = DateTime(year, month, d);
        
        // Lewati absen hari esok (karena belum terjadi)
        if (date.isAfter(now)) break;

        // Lewati hari Minggu
        if (date.weekday == DateTime.sunday) continue; 

        int randomizer = (namaPegawai.hashCode + d) % 100;
        
        if (randomizer < 75) { 
          // HADIR
          logs.add({
            "id": DateTime.now().microsecondsSinceEpoch + logs.length,
            "name": namaPegawai, "status": "Masuk",
            "datetime": DateTime(year, month, d, 07, 30 + (randomizer % 30)).toIso8601String(),
            "location": "Kantor Pusat", "imagePath": "", "keterangan": "-"
          });
          logs.add({
            "id": DateTime.now().microsecondsSinceEpoch + logs.length + 1,
            "name": namaPegawai, "status": "Pulang",
            "datetime": DateTime(year, month, d, 17, 00 + (randomizer % 50)).toIso8601String(),
            "location": "Kantor Pusat", "imagePath": "", "keterangan": "-"
          });
        } else if (randomizer < 85) {
          // SAKIT
          logs.add({"id": DateTime.now().microsecondsSinceEpoch + logs.length, "name": namaPegawai, "status": "Sakit", "datetime": DateTime(year, month, d, 08, 00).toIso8601String(), "location": "Tidak di lokasi", "imagePath": "", "keterangan": "Sakit Demam"});
        } else if (randomizer < 93) {
          // IZIN
          logs.add({"id": DateTime.now().microsecondsSinceEpoch + logs.length, "name": namaPegawai, "status": "Izin", "datetime": DateTime(year, month, d, 08, 00).toIso8601String(), "location": "Tidak di lokasi", "imagePath": "", "keterangan": "Urusan Keluarga"});
        } else {
          // ALPHA
          logs.add({"id": DateTime.now().microsecondsSinceEpoch + logs.length, "name": namaPegawai, "status": "Alpha", "datetime": DateTime(year, month, d, 08, 00).toIso8601String(), "location": "-", "imagePath": "", "keterangan": "Tanpa Keterangan"});
        }
      }
    }
    return logs;
  }

  static Future<void> saveAbsensi(List<Map<String, dynamic>> data) async {
    final prefs = await SharedPreferences.getInstance();
    String dataString = jsonEncode(data);
    await prefs.setString(keyAbsensi, dataString);
  }

  // ==========================================
  // MANAJEMEN HARI LIBUR
  // ==========================================

  static Future<List<String>> getHariLibur() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getStringList(keyLibur) ?? [];
  }

  static Future<void> saveHariLibur(List<String> dates) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(keyLibur, dates);
  }

  // ==========================================
  // MANAJEMEN JAM KERJA
  // ==========================================

  static Future<Map<String, String>> getJamKerja() async {
    final prefs = await SharedPreferences.getInstance();
    return {
      'masuk_awal': prefs.getString(keyJamMasukAwal) ?? "06:00",
      'masuk_akhir': prefs.getString(keyJamMasukAkhir) ?? "09:00",
      'pulang_awal': prefs.getString(keyJamPulangAwal) ?? "16:00",
      'pulang_akhir': prefs.getString(keyJamPulangAkhir) ?? "23:59",
    };
  }

  static Future<void> saveJamKerja(String mAwal, String mAkhir, String pAwal, String pAkhir) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(keyJamMasukAwal, mAwal);
    await prefs.setString(keyJamMasukAkhir, mAkhir);
    await prefs.setString(keyJamPulangAwal, pAwal);
    await prefs.setString(keyJamPulangAkhir, pAkhir);
  }
}