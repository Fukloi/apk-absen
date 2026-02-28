import 'dart:io';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw; // Widget untuk PDF
import 'package:printing/printing.dart'; // Fungsi Print
import 'package:flutter/foundation.dart' show kIsWeb; // Tambahan untuk deteksi Web
import 'login_page.dart';
import 'user_model.dart';
import 'absen_camera.dart';
import 'database_helper.dart';
import 'dart:ui';

// --- STYLE CONSTANTS ---
const Color kPrimaryColor = Colors.indigo;
const Color kBgColor = Color(0xFFF2F6FF); // Background abu kebiruan terang
const double kCardRadius = 16.0;

class DashboardPage extends StatefulWidget {
  final UserModel user;
  const DashboardPage({super.key, required this.user});

  @override
  State<DashboardPage> createState() => _DashboardPageState();
}

class RiwayatAbsen {
  final String waktu;
  final String lokasi;

  RiwayatAbsen({
    required this.waktu,
    required this.lokasi,
  });
}

class _DashboardPageState extends State<DashboardPage> {
  int currentIndex = 0;

  List<Map<String, dynamic>> get userRiwayat {
    final currentName = widget.user.fullName.isNotEmpty
        ? widget.user.fullName
        : widget.user.username;

    return attendanceData
        .where((item) => item['name'] == currentName)
        .toList()
      ..sort((a, b) => b['datetime'].compareTo(a['datetime']));
  }

  // Controllers Input User
  final usernameC = TextEditingController();
  final passwordC = TextEditingController();
  final fullNameC = TextEditingController();
  final birthPlaceC = TextEditingController();
  final addressC = TextEditingController();

  String selectedRole = 'user';
  String selectedGender = 'Laki-laki';
  DateTime? selectedBirthDate;

  // Filter & Data Absensi
  String searchQuery = "";
  String searchUserQuery = "";
  String filterStatus = "Semua";
  DateTime? filterDate;

  List<Map<String, dynamic>> attendanceData = [];
  List<String> holidayDates = [];

  // Data Jam Kerja (Default)
  Map<String, String> workHours = {
    'masuk_awal': "06:00", 'masuk_akhir': "09:00",
    'pulang_awal': "16:00", 'pulang_akhir': "23:59"
  };

  // Pagination for Data Table
  int _rowsPerPage = 10;
  int _sortColumnIndex = 0;
  bool _sortAscending = true;

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    final data = await DatabaseHelper.getAbsensi();
    final libur = await DatabaseHelper.getHariLibur();
    final jam = await DatabaseHelper.getJamKerja();

    setState(() {
      attendanceData =
          data.map((e) => Map<String, dynamic>.from(e)).toList();

      holidayDates = List<String>.from(libur);
      workHours = Map<String, String>.from(jam);
    });
  }
  List<RiwayatAbsen> riwayat = [];

  // --- LOGIKA FILTER DATA ABSENSI ---
  List<Map<String, dynamic>> get sortedAndFilteredData {
    String myName = widget.user.fullName.isNotEmpty ? widget.user.fullName : widget.user.username;
    bool isAdmin = widget.user.role == 'admin';

    var data = attendanceData.where((item) {
      final name = item['name'].toString().toLowerCase();
      final status = item['status'].toString();
      final query = searchQuery.toLowerCase();

      bool matchSearch = name.contains(query) || status.toLowerCase().contains(query);
      bool matchStatus = filterStatus == 'Semua' || status == filterStatus;

      // FILTER ROLE: Jika bukan admin, pastikan nama di data sama dengan nama user login
      bool matchRole = isAdmin ? true : (item['name'] == myName);

      bool matchDate = true;
      if (filterDate != null) {
        DateTime itemDate = DateTime.parse(item['datetime']);
        matchDate = itemDate.year == filterDate!.year &&
            itemDate.month == filterDate!.month &&
            itemDate.day == filterDate!.day;
      }
      return matchSearch && matchStatus && matchDate && matchRole;
    }).toList();

    // Sort Descending (Terbaru di atas)
    data.sort((a, b) => b['datetime'].compareTo(a['datetime']));
    return data;
  }

  // --- LOGIKA FILTER USER ---
  List<UserModel> get filteredUsers {
    if (searchUserQuery.isEmpty) return users;
    return users.where((u) {
      return u.username.toLowerCase().contains(searchUserQuery.toLowerCase()) ||
             u.fullName.toLowerCase().contains(searchUserQuery.toLowerCase());
    }).toList();
  }

  // =======================================================================
  // FITUR: DIALOG PILIH BULAN UNTUK PRINT
  // =======================================================================
  void _showPrintDialog() {
    int selectedMonth = DateTime.now().month;
    int selectedYear = DateTime.now().year;

    showDialog(
      context: context,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setStateDialog) {
            return AlertDialog(
              title: const Text("Cetak Laporan Bulanan"),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text("Pilih Periode Laporan:"),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Expanded(
                        child: DropdownButtonFormField<int>(
                          value: selectedMonth,
                          decoration: InputDecoration(labelText: "Bulan", border: OutlineInputBorder(borderRadius: BorderRadius.circular(10))),
                          items: List.generate(12, (index) => DropdownMenuItem(value: index + 1, child: Text(DateFormat('MMMM', 'id_ID').format(DateTime(2022, index + 1))))),
                          onChanged: (v) => setStateDialog(() => selectedMonth = v!),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: DropdownButtonFormField<int>(
                          value: selectedYear,
                          decoration: InputDecoration(labelText: "Tahun", border: OutlineInputBorder(borderRadius: BorderRadius.circular(10))),
                          items: List.generate(5, (index) => DropdownMenuItem(value: 2024 + index, child: Text("${2024 + index}"))),
                          onChanged: (v) => setStateDialog(() => selectedYear = v!),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
              actions: [
                TextButton(onPressed: () => Navigator.pop(context), child: const Text("Batal")),
                ElevatedButton.icon(
                  icon: const Icon(Icons.print),
                  label: const Text("Cetak PDF"),
                  style: ElevatedButton.styleFrom(backgroundColor: kPrimaryColor, foregroundColor: Colors.white),
                  onPressed: () {
                    Navigator.pop(context);
                    _printMatrixLaporan(selectedMonth, selectedYear);
                  },
                )
              ],
            );
          },
        );
      },
    );
  }

  // =======================================================================
  // LOGIC PRINT PDF [FIXED - MENDUKUNG MULTI-PAGE UNTUK ADMIN]
  // =======================================================================
  Future<void> _printMatrixLaporan(int month, int year) async {
    final doc = pw.Document();
    int daysInMonth = DateUtils.getDaysInMonth(year, month);

    bool isAdmin = widget.user.role == 'admin';
    List<UserModel> targetUsers;

    // JIKA ADMIN: Print semua pegawai, JIKA USER: Print dirinya sendiri
    if (isAdmin) {
      targetUsers = users.where((u) => u.role != 'admin').toList();
    } else {
      targetUsers = [widget.user];
    }

    // Header Kolom
    List<String> headers = ['No', 'Nama Pegawai'];
    for (int i = 1; i <= daysInMonth; i++) {
      headers.add(i.toString());
    }
    headers.addAll(['H', 'S', 'I', 'A']);

    List<List<dynamic>> tableData = [];

    // Loop Pegawai
    for (int i = 0; i < targetUsers.length; i++) {
      UserModel u = targetUsers[i];
      String displayName = u.fullName.isNotEmpty ? u.fullName : u.username;

      List<dynamic> row = [(i + 1).toString(), displayName];

      int totalH = 0, totalS = 0, totalI = 0, totalA = 0;

      // Loop Hari
      for (int d = 1; d <= daysInMonth; d++) {
        String code = "";
        PdfColor color = PdfColors.black;

        // Ambil semua log hari itu
        List<Map<String, dynamic>> logsHariIni = attendanceData.where((log) {
          DateTime logDate = DateTime.parse(log["datetime"]);
          bool matchUser = log["name"] == u.fullName || log["name"] == u.username;

          return matchUser &&
              logDate.year == year &&
              logDate.month == month &&
              logDate.day == d;
        }).toList();

        // ===== STATUS PRIORITAS =====
        if (logsHariIni.any((x) => x["status"] == "Masuk")) {
          code = "H";
          color = PdfColors.green700;
          totalH++;
        } else if (logsHariIni.any((x) => x["status"] == "Sakit")) {
          code = "S";
          color = PdfColors.orange;
          totalS++;
        } else if (logsHariIni.any((x) => x["status"] == "Izin")) {
          code = "I";
          color = PdfColors.blue;
          totalI++;
        } else if (logsHariIni.any((x) => x["status"] == "Alpha")) {
          code = "A";
          color = PdfColors.red;
          totalA++;
        }

        row.add(
          pw.Text(
            code,
            textAlign: pw.TextAlign.center,
            style: pw.TextStyle(
              fontSize: 8,
              fontWeight: pw.FontWeight.bold,
              color: color,
            ),
          ),
        );
      }

      // Total Kolom Akhir
      row.add(totalH.toString());
      row.add(totalS.toString());
      row.add(totalI.toString());
      row.add(totalA.toString());

      tableData.add(row);
    }

    // ===== PDF PAGE DENGAN MULTIPAGE =====
    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4.landscape,
        margin: const pw.EdgeInsets.all(20),
        build: (context) {
          return [
            pw.Text(
              "REKAPITULASI ABSENSI BULANAN",
              style: pw.TextStyle(
                fontSize: 16,
                fontWeight: pw.FontWeight.bold,
              ),
            ),
            pw.Text(
              "Periode: ${DateFormat('MMMM yyyy', 'id_ID').format(DateTime(year, month))}",
              style: const pw.TextStyle(fontSize: 10),
            ),
            pw.SizedBox(height: 12),

            pw.Table.fromTextArray(
              headers: headers,
              data: tableData,
              headerStyle: pw.TextStyle(
                fontWeight: pw.FontWeight.bold,
                color: PdfColors.white,
                fontSize: 8,
              ),
              headerDecoration: const pw.BoxDecoration(
                color: PdfColors.indigo,
              ),
              cellAlignment: pw.Alignment.center,
              cellStyle: const pw.TextStyle(fontSize: 8),
              columnWidths: {
                0: const pw.FixedColumnWidth(20),
                1: const pw.FixedColumnWidth(80), 
              },
            ),

            pw.SizedBox(height: 10),
            pw.Text(
              "H=Hadir | S=Sakit | I=Izin | A=Alpha",
              style: const pw.TextStyle(fontSize: 8),
            ),
          ];
        },
      ),
    );

    await Printing.layoutPdf(
      onLayout: (format) async => doc.save(),
    );
  }

  // --- LOGIKA PROCESS ABSEN ---
  bool _isWithinTime(String start, String end) {
    DateTime now = DateTime.now();
    List<String> startSplit = start.split(':');
    DateTime startTime = DateTime(now.year, now.month, now.day, int.parse(startSplit[0]), int.parse(startSplit[1]));
    List<String> endSplit = end.split(':');
    DateTime endTime = DateTime(now.year, now.month, now.day, int.parse(endSplit[0]), int.parse(endSplit[1]));
    return now.isAfter(startTime) && now.isBefore(endTime);
  }

  Future<void> processAbsen(String tipe) async {
    if (tipe == "Masuk") {
      if (!_isWithinTime(workHours['masuk_awal']!, workHours['masuk_akhir']!)) {
        showSnack("Absen Masuk hanya pukul ${workHours['masuk_awal']} - ${workHours['masuk_akhir']}", Colors.red);
        return;
      }
    } else if (tipe == "Pulang") {
      if (!_isWithinTime(workHours['pulang_awal']!, workHours['pulang_akhir']!)) {
        showSnack("Absen Pulang hanya pukul ${workHours['pulang_awal']} - ${workHours['pulang_akhir']}", Colors.red);
        return;
      }
    }

    final result = await Navigator.push(context, MaterialPageRoute(builder: (_) => const AbsenCameraPage()));
    if (result != null && result is Map) {
      _saveAbsenData(tipe: tipe, address: result['address'], imagePath: result['imagePath']);
    }
  }

  void processIzinSakit(String tipe) {
    TextEditingController alasanC = TextEditingController();
    showDialog(context: context, builder: (ctx) => AlertDialog(title: Text("Input $tipe"), content: TextField(controller: alasanC, decoration: const InputDecoration(hintText: "Alasan...")), actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text("Batal")), ElevatedButton(onPressed: () { if(alasanC.text.isEmpty) return; Navigator.pop(ctx); _saveAbsenData(tipe: tipe, address: "Tidak di lokasi", imagePath: "", keterangan: alasanC.text); }, child: const Text("Kirim"))]));
  }

  Future<void> _saveAbsenData({required String tipe, required String address, required String imagePath, String keterangan = "-"}) async {
    final newItem = { "id": DateTime.now().millisecondsSinceEpoch, "name": widget.user.fullName.isNotEmpty ? widget.user.fullName : widget.user.username, "status": tipe, "datetime": DateTime.now().toIso8601String(), "location": address, "imagePath": imagePath, "keterangan": keterangan };
    setState(() => attendanceData.add(newItem)); await DatabaseHelper.saveAbsensi(attendanceData);
    showSnack("Berhasil input status: $tipe", Colors.green);
  }

  // --- DIALOGS: DELETE RANGE ---
  void _showDeleteRangeDialog() {
    DateTime? startDate, endDate;
    showDialog(context: context, builder: (context) => StatefulBuilder(builder: (context, setStateDialog) => AlertDialog(
      title: const Text("Hapus Data Periode"),
      content: Column(mainAxisSize: MainAxisSize.min, children: [
        const Text("Pilih rentang tanggal data yang akan dihapus permanen."),
        const SizedBox(height: 16),
        ListTile(title: Text(startDate == null ? "Pilih Tanggal Mulai" : DateFormat('dd MMM yyyy').format(startDate!)), leading: const Icon(Icons.date_range, color: kPrimaryColor), onTap: () async { DateTime? p = await showDatePicker(context: context, initialDate: DateTime.now(), firstDate: DateTime(2020), lastDate: DateTime(2030)); if (p != null) setStateDialog(() => startDate = p); }),
        ListTile(title: Text(endDate == null ? "Pilih Tanggal Akhir" : DateFormat('dd MMM yyyy').format(endDate!)), leading: const Icon(Icons.date_range, color: kPrimaryColor), onTap: () async { DateTime? p = await showDatePicker(context: context, initialDate: DateTime.now(), firstDate: DateTime(2020), lastDate: DateTime(2030)); if (p != null) setStateDialog(() => endDate = p); }),
      ]),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text("Batal")),
        ElevatedButton(style: ElevatedButton.styleFrom(backgroundColor: Colors.red, foregroundColor: Colors.white), onPressed: () async {
          if (startDate == null || endDate == null) return;
          int initialCount = attendanceData.length;
          attendanceData.removeWhere((item) {
            DateTime d = DateTime.parse(item['datetime']); DateTime dateData = DateTime(d.year, d.month, d.day); DateTime start = DateTime(startDate!.year, startDate!.month, startDate!.day); DateTime end = DateTime(endDate!.year, endDate!.month, endDate!.day);
            return (dateData.isAtSameMomentAs(start) || dateData.isAfter(start)) && (dateData.isAtSameMomentAs(end) || dateData.isBefore(end));
          });
          await DatabaseHelper.saveAbsensi(attendanceData); Navigator.pop(context); setState(() {});
          showSnack("Berhasil menghapus ${initialCount - attendanceData.length} data", Colors.red);
        }, child: const Text("Hapus Data"))
      ],
    )));
  }

  // --- DIALOG: ATUR JAM KERJA ---
  void _showJamKerjaDialog() {
    TextEditingController maC = TextEditingController(text: workHours['masuk_awal']);
    TextEditingController mbC = TextEditingController(text: workHours['masuk_akhir']);
    TextEditingController paC = TextEditingController(text: workHours['pulang_awal']);
    TextEditingController pbC = TextEditingController(text: workHours['pulang_akhir']);

    showDialog(context: context, builder: (ctx) => AlertDialog(
      title: const Text("Atur Jam Absen"),
      content: SingleChildScrollView(child: Column(children: [
        const Text("Format: HH:mm (24 Jam)", style: TextStyle(fontSize: 12, color: Colors.grey)), const SizedBox(height: 15),
        const Text("Jadwal Masuk", style: TextStyle(fontWeight: FontWeight.bold, color: kPrimaryColor)),
        _buildJamInput("Mulai", maC), _buildJamInput("Batas Akhir", mbC),
        const Divider(),
        const Text("Jadwal Pulang", style: TextStyle(fontWeight: FontWeight.bold, color: kPrimaryColor)),
        _buildJamInput("Mulai", paC), _buildJamInput("Batas Akhir", pbC),
      ])),
      actions: [TextButton(onPressed: ()=>Navigator.pop(ctx), child: const Text("Batal")), ElevatedButton(onPressed: () async { await DatabaseHelper.saveJamKerja(maC.text, mbC.text, paC.text, pbC.text); setState(() { workHours = {'masuk_awal': maC.text, 'masuk_akhir': mbC.text, 'pulang_awal': paC.text, 'pulang_akhir': pbC.text}; }); Navigator.pop(ctx); showSnack("Jam kerja disimpan!", Colors.green); }, child: const Text("Simpan"))],
    ));
  }

  // --- DIALOG: KELOLA HARI LIBUR ---
  void _showHolidayDialog() {
    showDialog(
      context: context,
      builder: (context) {
        return StatefulBuilder(
          builder: (ctx, setStateDialog) {
            return AlertDialog(
              title: const Text("Kelola Hari Libur"),
              content: SizedBox(
                height: 300,
                width: double.maxFinite,
                child: Column(
                  children: [
                    ElevatedButton.icon(
                      icon: const Icon(Icons.add),
                      label: const Text("Tambah Tanggal Merah"),
                      style: ElevatedButton.styleFrom(backgroundColor: kPrimaryColor, foregroundColor: Colors.white),
                      onPressed: () async {
                        DateTime? p = await showDatePicker(context: context, initialDate: DateTime.now(), firstDate: DateTime(2025), lastDate: DateTime(2030));
                        if (p != null) {
                          String d = DateFormat('yyyy-MM-dd').format(p);
                          if (!holidayDates.contains(d)) {
                            holidayDates.add(d);
                            await DatabaseHelper.saveHariLibur(holidayDates);
                            setState(() {});
                            setStateDialog(() {}); // Refresh dialog
                          }
                        }
                      },
                    ),
                    const SizedBox(height: 10),
                    Expanded(
                      child: holidayDates.isEmpty
                      ? const Center(child: Text("Belum ada hari libur"))
                      : ListView.builder(
                          itemCount: holidayDates.length,
                          itemBuilder: (c, i) {
                            return Card(
                              margin: const EdgeInsets.symmetric(vertical: 4),
                              child: ListTile(
                                dense: true,
                                title: Text(DateFormat('EEEE, dd MMM yyyy', 'id_ID').format(DateTime.parse(holidayDates[i]))),
                                leading: const Icon(Icons.event_busy, color: Colors.red),
                                trailing: IconButton(
                                  icon: const Icon(Icons.delete, color: Colors.grey),
                                  onPressed: () async {
                                    holidayDates.removeAt(i);
                                    await DatabaseHelper.saveHariLibur(holidayDates);
                                    setState(() {});
                                    setStateDialog(() {});
                                  },
                                ),
                              ),
                            );
                          },
                        ),
                    )
                  ],
                ),
              ),
              actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text("Tutup"))],
            );
          },
        );
      },
    );
  }

  void _generateAlpha() async {
    String todayStr = DateFormat('yyyy-MM-dd').format(DateTime.now());
    if (holidayDates.contains(todayStr)) { showSnack("Hari ini libur.", Colors.orange); return; }
    List<UserModel> targetUsers = users.where((u) => u.role != 'admin').toList();
    int countAlpha = 0;
    for (var user in targetUsers) {
      String checkName = user.fullName.isNotEmpty ? user.fullName : user.username;
      bool hasPresent = attendanceData.any((data) { DateTime dt = DateTime.parse(data['datetime']); return data['name'] == checkName && DateFormat('yyyy-MM-dd').format(dt) == todayStr; });
      if (!hasPresent) { attendanceData.add({ "id": DateTime.now().millisecondsSinceEpoch + countAlpha, "name": checkName, "status": "Alpha", "datetime": DateTime.now().toIso8601String(), "location": "-", "imagePath": "", "keterangan": "Otomatis oleh Admin"}); countAlpha++; }
    }
    if (countAlpha > 0) { setState(() {}); await DatabaseHelper.saveAbsensi(attendanceData); showSnack("Berhasil tandai $countAlpha Alpha.", Colors.red); } else { showSnack("Semua pegawai sudah ada status.", Colors.green); }
  }

  String formatTime(String isoString) => DateFormat('HH:mm\ndd-MM-yyyy').format(DateTime.parse(isoString));

  @override
  Widget build(BuildContext context) {
    final isAdmin = widget.user.role == 'admin';

    List<Widget> tabs = [];
    List<NavigationDestination> navs = [];

    if (isAdmin) {
      tabs.add(adminDashboardTab());
      navs.add(const NavigationDestination(
        icon: Icon(Icons.dashboard_customize_outlined),
        selectedIcon: Icon(Icons.dashboard),
        label: 'Panel Admin',
      ));
    } else {
      tabs.add(absenTab());
      navs.add(const NavigationDestination(
        icon: Icon(Icons.fingerprint_outlined),
        selectedIcon: Icon(Icons.fingerprint),
        label: 'Absen',
      ));
    }

    tabs.add(riwayatTab());
    navs.add(const NavigationDestination(
      icon: Icon(Icons.description_outlined),
      selectedIcon: Icon(Icons.description),
      label: 'Laporan',
    ));

    if (isAdmin) {
      tabs.add(kelolaUserTab());
      navs.add(const NavigationDestination(
        icon: Icon(Icons.people_outline),
        selectedIcon: Icon(Icons.people),
        label: 'User',
      ));
    }

    tabs.add(profilTab());
    navs.add(const NavigationDestination(
      icon: Icon(Icons.person_outline),
      selectedIcon: Icon(Icons.person),
      label: 'Profil',
    ));

    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          image: DecorationImage(
            image: AssetImage("assets/images/bg_dashboard.png"),
            fit: BoxFit.cover,
          ),
        ),

        child: SafeArea(
          child: Column(
            children: [
              // APPBAR
              AppBar(
                title: Text(
                  isAdmin
                      ? 'Dashboard ADMIN'
                      : 'Halo, ${widget.user.username}',
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
                backgroundColor: Colors.transparent,
                elevation: 0,
                centerTitle: true,
                automaticallyImplyLeading: false,
              ),

              // BODY TAB
              Expanded(
                child: IndexedStack(
                  index: currentIndex,
                  children: tabs,
                ),
              ),
            ],
          ),
        ),
      ),

      // NAVBAR
      bottomNavigationBar: NavigationBar(
        selectedIndex: currentIndex,
        onDestinationSelected: (i) =>
            setState(() => currentIndex = i),
        indicatorColor: kPrimaryColor.withOpacity(0.2),
        backgroundColor: Colors.transparent,
        elevation: 0,
        destinations: navs,
      ),
    );
  }

  // ================= TAB 1: ABSEN / DASHBOARD =================

  Widget absenTab() {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(30),
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 15, sigmaY: 15),
            child: Container(
              padding: const EdgeInsets.all(28),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(30),
                color: Colors.white.withOpacity(0.25),
                border: Border.all(color: Colors.white.withOpacity(0.3)),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  /// ICON
                  Container(
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: Colors.indigo.withOpacity(0.1),
                    ),
                    child: const Icon(Icons.fingerprint,
                        size: 80, color: Colors.indigo),
                  ),

                  const SizedBox(height: 20),

                  /// TITLE
                  const Text(
                    "Catat Kehadiran",
                    style: TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.bold,
                      color: Colors.black87,
                    ),
                  ),

                  const SizedBox(height: 15),

                  /// JADWAL
                  Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 16, vertical: 12),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(15),
                      color: Colors.indigo.withOpacity(0.08),
                    ),
                    child: Text(
                      "Jadwal Masuk: ${workHours['masuk_awal']} - ${workHours['masuk_akhir']}\n"
                          "Jadwal Pulang: ${workHours['pulang_awal']} - ${workHours['pulang_akhir']}",
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w500,
                          color: Colors.indigo),
                    ),
                  ),

                  const SizedBox(height: 30),

                  /// BUTTON MASUK
                  _glassButton(
                    label: "ABSEN MASUK",
                    icon: Icons.login,
                    color: Colors.indigo,
                    onTap: () => processAbsen("Masuk"),
                  ),

                  const SizedBox(height: 18),

                  /// BUTTON PULANG
                  _glassButton(
                    label: "ABSEN PULANG",
                    icon: Icons.logout,
                    color: Colors.orange,
                    onTap: () => processAbsen("Pulang"),
                  ),

                  const SizedBox(height: 28),

                  Row(
                    children: [
                      Expanded(
                        child: _softButton(
                          label: "IZIN",
                          icon: Icons.assignment,
                          color: Colors.blue,
                          onTap: () => processIzinSakit("Izin"),
                        ),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: _softButton(
                          label: "SAKIT",
                          icon: Icons.local_hospital,
                          color: Colors.red,
                          onTap: () => processIzinSakit("Sakit"),
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: 30),

                  // ================= RIWAYAT ABSEN =================
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      "Riwayat Absen Terakhir",
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: Colors.grey[800],
                      ),
                    ),
                  ),

                  const SizedBox(height: 12),

                  userRiwayat.isEmpty
                      ? const Text(
                    "Belum ada riwayat absen",
                    style: TextStyle(color: Colors.grey),
                  )
                      : Column(
                    children: userRiwayat.take(5).map((item) {
                      return Container(
                        margin: const EdgeInsets.only(bottom: 10),
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(12),
                          color: Colors.white.withOpacity(0.3),
                          border: Border.all(color: Colors.white.withOpacity(0.4)),
                        ),
                        child: Row(
                          children: [
                            Icon(
                              Icons.location_on,
                              size: 18,
                              color: Colors.indigo,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    item['location'] == "Tidak di lokasi"
                                        ? item['keterangan']
                                        : item['location'],
                                    style: const TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w500),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    DateFormat('dd MMM yyyy, HH:mm')
                                        .format(DateTime.parse(item['datetime'])),
                                    style: const TextStyle(
                                        fontSize: 11, color: Colors.grey),
                                  ),
                                ],
                              ),
                            ),
                            _buildStatusBadge(item['status']),
                          ],
                        ),
                      );
                    }).toList(),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _glassButton({
    required String label,
    required IconData icon,
    required Color color,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        height: 60,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(20),
          gradient: LinearGradient(
            colors: [
              color.withOpacity(0.9),
              color.withOpacity(0.7),
            ],
          ),
          boxShadow: [
            BoxShadow(
              color: color.withOpacity(0.4),
              blurRadius: 15,
              offset: const Offset(0, 6),
            )
          ],
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, color: Colors.white),
            const SizedBox(width: 10),
            Text(
              label,
              style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                  fontSize: 16),
            )
          ],
        ),
      ),
    );
  }

  Widget _softButton({
    required String label,
    required IconData icon,
    required Color color,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        height: 50,
        decoration: BoxDecoration(
          color: color.withOpacity(0.1),
          borderRadius: BorderRadius.circular(15),
          border: Border.all(color: color.withOpacity(0.4)),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, color: color, size: 20),
            const SizedBox(width: 6),
            Text(
              label,
              style: TextStyle(
                  color: color,
                  fontWeight: FontWeight.w600),
            )
          ],
        ),
      ),
    );
  }

  Widget adminDashboardTab() {
    return ListView(padding: const EdgeInsets.all(20), children: [
      _buildAdminMenuCard("Atur Jam Absen", "Setting jam masuk & pulang.", Icons.access_time, Colors.purple, _showJamKerjaDialog),
      _buildAdminMenuCard("Kelola Hari Libur", "Atur tanggal merah & libur nasional.", Icons.calendar_month, Colors.blue, _showHolidayDialog),
      _buildAdminMenuCard("Hapus Data Periode", "Hapus data absensi berdasarkan rentang tanggal.", Icons.delete_sweep, Colors.orange, _showDeleteRangeDialog),
      _buildAdminMenuCard("Rekap Alpha Otomatis", "Tandai pegawai yang tidak absen hari ini.", Icons.access_time_filled, Colors.red, () async { if(await _confirm("Jalankan Rekap Alpha?")) _generateAlpha(); }),
    ]);
  }

  // ================= TAB 2: RIWAYAT/LAPORAN =================

  Widget riwayatTab() {
    return Column(
      children: [
        // Header
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
          child: Card(
            elevation: 2, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(kCardRadius)),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          decoration: InputDecoration(hintText: "Cari Nama/Lokasi...", prefixIcon: const Icon(Icons.search, color: Colors.grey), filled: true, fillColor: kBgColor, border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none), contentPadding: const EdgeInsets.symmetric(horizontal: 16)),
                          onChanged: (v) => setState(() => searchQuery = v),
                        ),
                      ),
                      const SizedBox(width: 8),
                      InkWell(onTap: _showPrintDialog, child: Container(padding: const EdgeInsets.all(12), decoration: BoxDecoration(color: kPrimaryColor.withOpacity(0.1), borderRadius: BorderRadius.circular(12)), child: const Icon(Icons.print, color: kPrimaryColor))),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(children: [
                    Expanded(child: InkWell(onTap: () async { DateTime? p = await showDatePicker(context: context, initialDate: DateTime.now(), firstDate: DateTime(2020), lastDate: DateTime(2030)); if (p != null) setState(() => filterDate = p); }, child: Container(padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14), decoration: BoxDecoration(color: kBgColor, borderRadius: BorderRadius.circular(12)), child: Row(children: [Icon(Icons.calendar_today, size: 18, color: kPrimaryColor), const SizedBox(width: 8), Flexible(child: Text(filterDate == null ? "Tanggal" : DateFormat('dd/MM/yy').format(filterDate!), style: const TextStyle(fontWeight: FontWeight.w500), overflow: TextOverflow.ellipsis))])))),
                    const SizedBox(width: 8),
                    Expanded(child: Container(padding: const EdgeInsets.symmetric(horizontal: 12), decoration: BoxDecoration(color: kBgColor, borderRadius: BorderRadius.circular(12)), child: DropdownButtonHideUnderline(child: DropdownButton<String>(value: filterStatus, isExpanded: true, icon: const Icon(Icons.arrow_drop_down, color: kPrimaryColor), items: ["Semua", "Masuk", "Pulang", "Izin", "Sakit", "Alpha"].map((e) => DropdownMenuItem(value: e, child: Text(e, style: const TextStyle(fontSize: 13), overflow: TextOverflow.ellipsis))).toList(), onChanged: (v) => setState(() => filterStatus = v!))))),
                    const SizedBox(width: 8),
                    InkWell(onTap: (){ setState((){searchQuery=""; filterStatus="Semua"; filterDate=null;}); }, child: Container(padding: const EdgeInsets.all(12), decoration: BoxDecoration(color: Colors.red.shade50, borderRadius: BorderRadius.circular(12)), child: const Icon(Icons.refresh, color: Colors.red))),
                  ]),
                ],
              ),
            ),
          ),
        ),

        // Tabel Data Pagination
        Expanded(
          child: SingleChildScrollView(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: Card(
                elevation: 3,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(kCardRadius)),
                clipBehavior: Clip.antiAlias,
                child: PaginatedDataTable(
                  header: const Text("Data Absensi", style: TextStyle(fontWeight: FontWeight.bold)),
                  rowsPerPage: _rowsPerPage,
                  availableRowsPerPage: const [10, 20, 50],
                  onRowsPerPageChanged: (r) { setState(() { _rowsPerPage = r!; }); },
                  sortColumnIndex: _sortColumnIndex,
                  sortAscending: _sortAscending,
                  columns: const [
                    DataColumn(label: Text('No', style: TextStyle(fontWeight: FontWeight.bold))),
                    DataColumn(label: Text('Pegawai', style: TextStyle(fontWeight: FontWeight.bold))),
                    DataColumn(label: Text('Status', style: TextStyle(fontWeight: FontWeight.bold))),
                    DataColumn(label: Text('Waktu', style: TextStyle(fontWeight: FontWeight.bold))),
                    DataColumn(label: Text('Ket/Lokasi', style: TextStyle(fontWeight: FontWeight.bold))),
                    DataColumn(label: Text('Aksi', style: TextStyle(fontWeight: FontWeight.bold))),
                  ],
                  // Menggunakan DataSource
                  source: _AttendanceDataSource(
                    sortedAndFilteredData,
                    context,
                    widget.user.role == 'admin',
                    (item) => _showDetailDialog(item),
                    (item) async { if(await _confirm("Hapus data ini?")) { setState(() => attendanceData.remove(item)); DatabaseHelper.saveAbsensi(attendanceData); } }
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  // ================= TAB 3: KELOLA USER =================

  Widget kelolaUserTab() {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(16),
          child: Card(
            elevation: 2, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(kCardRadius)),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Row(children: [
                Expanded(child: TextField(decoration: InputDecoration(hintText: "Cari Username...", prefixIcon: const Icon(Icons.person_search, color: Colors.grey), filled: true, fillColor: kBgColor, border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none), contentPadding: const EdgeInsets.symmetric(horizontal: 16)), onChanged: (v) => setState(() => searchUserQuery = v))),
                const SizedBox(width: 12),
                ElevatedButton.icon(style: ElevatedButton.styleFrom(backgroundColor: kPrimaryColor, foregroundColor: Colors.white, padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))), icon: const Icon(Icons.add), label: const Text("Tambah"), onPressed: () => _showUserDialog(null))
              ]),
            ),
          ),
        ),
        Expanded(
          child: SingleChildScrollView(
            scrollDirection: Axis.vertical,
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Card(
                  elevation: 3, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(kCardRadius)),
                  clipBehavior: Clip.antiAlias,
                  child: DataTable(
                    headingRowColor: MaterialStateProperty.all(kPrimaryColor.withOpacity(0.08)), headingRowHeight: 50,
                    columns: const [DataColumn(label: Text('No', style: TextStyle(fontWeight: FontWeight.bold))), DataColumn(label: Text('User Info', style: TextStyle(fontWeight: FontWeight.bold))), DataColumn(label: Text('Role', style: TextStyle(fontWeight: FontWeight.bold))), DataColumn(label: Text('Aksi', style: TextStyle(fontWeight: FontWeight.bold)))],
                    rows: List.generate(filteredUsers.length, (index) {
                      final u = filteredUsers[index]; final isAdminUser = u.role == 'admin';
                      return DataRow(cells: [
                        DataCell(Text("${index + 1}")),
                        DataCell(Row(children: [
                          CircleAvatar(radius: 16, backgroundColor: isAdminUser ? Colors.orange.shade100 : Colors.blue.shade100, child: Icon(Icons.person, size: 18, color: isAdminUser ? Colors.orange[800] : Colors.blue[800])),
                          const SizedBox(width: 12),
                          Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.center, children: [Text(u.username, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)), if(!isAdminUser) Text(u.fullName, style: TextStyle(fontSize: 11, color: Colors.grey[600]))])
                        ])),
                        DataCell(_buildRoleBadge(u.role)),
                        DataCell(Row(children: [
                          IconButton(tooltip: "Edit User", icon: const Icon(Icons.edit_outlined, color: Colors.blue), onPressed: () => _showUserDialog(u)),
                          if (u.username != widget.user.username) IconButton(tooltip: "Hapus User", icon: const Icon(Icons.delete_outline, color: Colors.red), onPressed: () async { if(await _confirm("Hapus user ${u.username}?")) setState(() => users.removeAt(index)); })
                        ])),
                      ]);
                    }),
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  // ================= TAB 4: PROFIL =================
  Widget profilTab() {
    bool isAdmin = widget.user.role == 'admin';

    return SingleChildScrollView(
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Card(
            elevation: 4,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 40, horizontal: 20),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  CircleAvatar(
                    radius: 60,
                    backgroundColor: kPrimaryColor,
                    child: Text(
                      widget.user.username[0].toUpperCase(),
                      style: const TextStyle(fontSize: 48, color: Colors.white, fontWeight: FontWeight.bold),
                    ),
                  ),
                  const SizedBox(height: 20),
                  Text(
                    widget.user.username,
                    style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold, color: Colors.grey[800]),
                  ),
                  const SizedBox(height: 8),
                  _buildRoleBadge(widget.user.role, isLarge: true),
                  const SizedBox(height: 30),

                  // --- BAGIAN INFORMASI AKUN (HANYA UNTUK NON-ADMIN) ---
                  if (!isAdmin) ...[
                    const Divider(),
                    const SizedBox(height: 16),
                    const Align(
                      alignment: Alignment.centerLeft,
                      child: Text(
                        "Informasi Akun",
                        style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: kPrimaryColor),
                      ),
                    ),
                    const SizedBox(height: 20),
                    
                    _buildProfileInfoItem(
                      Icons.badge_outlined,
                      "Nama Lengkap",
                      widget.user.fullName.isNotEmpty ? widget.user.fullName : "-",
                    ),
                    _buildProfileInfoItem(
                      Icons.cake_outlined,
                      "Tempat, Tgl Lahir",
                      "${widget.user.birthPlace.isNotEmpty ? widget.user.birthPlace : '-'}, "
                      "${widget.user.birthDate.isNotEmpty ? widget.user.birthDate : '-'}",
                    ),
                    _buildProfileInfoItem(
                      Icons.wc_outlined,
                      "Jenis Kelamin",
                      widget.user.gender.isNotEmpty ? widget.user.gender : "-",
                    ),
                    _buildProfileInfoItem(
                      Icons.home_outlined,
                      "Alamat",
                      widget.user.address.isNotEmpty ? widget.user.address : "-",
                    ),
                    const SizedBox(height: 20),
                  ] else ...[
                    const SizedBox(height: 10),
                  ],

                  // --- TOMBOL LOGOUT ---
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.red.shade50,
                        foregroundColor: Colors.red,
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
                      ),
                      icon: const Icon(Icons.logout_rounded),
                      label: const Text("KELUAR APLIKASI", style: TextStyle(fontWeight: FontWeight.bold)),
                      onPressed: () => Navigator.pushAndRemoveUntil(
                        context,
                        MaterialPageRoute(builder: (_) => const LoginPage()),
                        (_) => false,
                      ),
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

  // --- WIDGET BANTUAN UNTUK BARIS PROFIL ---
  Widget _buildProfileInfoItem(IconData icon, String title, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: Colors.grey[600], size: 24),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: TextStyle(fontSize: 12, color: Colors.grey[500])),
                const SizedBox(height: 4),
                Text(
                  value,
                  style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w500),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ---------------- DIALOGS & WIDGET HELPERS ----------------

  void _showUserDialog(UserModel? u) {
    bool isEdit = u != null;
    usernameC.text = isEdit ? u.username : ""; passwordC.clear();
    if(isEdit && u.role != 'admin') { fullNameC.text = u.fullName; birthPlaceC.text = u.birthPlace; addressC.text = u.address; selectedGender = u.gender; selectedBirthDate = u.birthDate.isNotEmpty ? DateTime.tryParse(u.birthDate) : null; }
    else { fullNameC.clear(); birthPlaceC.clear(); addressC.clear(); selectedBirthDate = null; }
    selectedRole = isEdit ? u.role : 'user';
    bool isObscure = true;

    showDialog(context: context, builder: (context) => StatefulBuilder(builder: (ctx, setStateDialog) => AlertDialog(
      title: Text(isEdit ? "Edit User" : "Tambah User"), content: SizedBox(width: 400, child: SingleChildScrollView(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text("Akun Login", style: TextStyle(fontWeight: FontWeight.bold, color: kPrimaryColor)), const SizedBox(height: 10),
        _buildInput(usernameC, "Username", Icons.person), const SizedBox(height: 10),
        TextField(controller: passwordC, obscureText: isObscure, decoration: InputDecoration(labelText: "Password", prefixIcon: const Icon(Icons.lock_outline), border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)), suffixIcon: IconButton(icon: Icon(isObscure?Icons.visibility_off:Icons.visibility), onPressed: ()=>setStateDialog(()=>isObscure=!isObscure)))), const SizedBox(height: 10),
        DropdownButtonFormField(value: selectedRole, decoration: InputDecoration(labelText: "Role", prefixIcon: const Icon(Icons.admin_panel_settings_outlined), border: OutlineInputBorder(borderRadius: BorderRadius.circular(10))), items: ['admin','user','sales'].map((e)=>DropdownMenuItem(value:e,child:Text(e.toUpperCase()))).toList(), onChanged: (v)=>setStateDialog(()=>selectedRole=v!)),

        if(selectedRole != 'admin') ...[
          const SizedBox(height: 20), const Text("Biodata Lengkap", style: TextStyle(fontWeight: FontWeight.bold, color: kPrimaryColor)), const Divider(), const SizedBox(height: 10),
          _buildInput(fullNameC, "Nama Lengkap", Icons.badge_outlined), const SizedBox(height: 10),
          _buildInput(birthPlaceC, "Tempat Lahir", Icons.location_city), const SizedBox(height: 10),
          InkWell(onTap: () async { DateTime? p = await showDatePicker(context: context, initialDate: DateTime(2000), firstDate: DateTime(1950), lastDate: DateTime.now()); if(p!=null) setStateDialog(()=>selectedBirthDate=p); }, child: _buildInput(TextEditingController(text: selectedBirthDate==null ? "" : DateFormat('yyyy-MM-dd').format(selectedBirthDate!)), "Tgl Lahir", Icons.calendar_today, enabled: false)), const SizedBox(height: 10),
          DropdownButtonFormField(value: selectedGender, decoration: InputDecoration(labelText: "Gender", prefixIcon: const Icon(Icons.wc), border: OutlineInputBorder(borderRadius: BorderRadius.circular(10))), items: ['Laki-laki','Perempuan'].map((e)=>DropdownMenuItem(value:e,child:Text(e))).toList(), onChanged: (v)=>setStateDialog(()=>selectedGender=v!)), const SizedBox(height: 10),
          _buildInput(addressC, "Alamat", Icons.home_outlined),
        ]
      ]))),
      actions: [TextButton(onPressed: ()=>Navigator.pop(context), child: const Text("Batal")), ElevatedButton(onPressed: (){
        if(!isEdit && (usernameC.text.isEmpty || passwordC.text.isEmpty)) return;
        if(isEdit) { setState((){ u!.role = selectedRole; if(passwordC.text.isNotEmpty) u.password = passwordC.text; if(selectedRole != 'admin') { u.fullName=fullNameC.text; u.birthPlace=birthPlaceC.text; u.address=addressC.text; u.gender=selectedGender; u.birthDate=selectedBirthDate!=null?DateFormat('yyyy-MM-dd').format(selectedBirthDate!):""; } }); }
        else { setState(() { users.add(UserModel(username: usernameC.text, password: passwordC.text, role: selectedRole, fullName: selectedRole == 'admin' ? '' : fullNameC.text, birthPlace: selectedRole == 'admin' ? '' : birthPlaceC.text, gender: selectedRole == 'admin' ? 'Laki-laki' : selectedGender, address: selectedRole == 'admin' ? '' : addressC.text, birthDate: (selectedRole != 'admin' && selectedBirthDate != null) ? DateFormat('yyyy-MM-dd').format(selectedBirthDate!) : "")); }); }
        Navigator.pop(context);
      }, child: const Text("Simpan"))],
    )));
  }

  void _showDetailDialog(Map<String, dynamic> item) {
    showDialog(
      context: context,
      builder: (ctx) {
        // --- LOGIKA MENAMPILKAN GAMBAR (MENDUKUNG WEB & MOBILE) ---
        Widget imageWidget;
        String path = item['imagePath'] ?? "";

        if (path.isEmpty) {
          imageWidget = Container(height: 150, decoration: BoxDecoration(color: Colors.grey[200], borderRadius: BorderRadius.circular(12)), child: const Center(child: Icon(Icons.image_not_supported, size: 50, color: Colors.grey)));
        } else if (kIsWeb) {
          // Jika jalan di Chrome / Web
          imageWidget = ClipRRect(borderRadius: BorderRadius.circular(12), child: Image.network(path, height: 200, width: double.infinity, fit: BoxFit.cover, errorBuilder: (c, e, s) => const Icon(Icons.broken_image, size: 50, color: Colors.grey)));
        } else {
          // Jika jalan di Android / iOS
          if (File(path).existsSync()) {
            imageWidget = ClipRRect(borderRadius: BorderRadius.circular(12), child: Image.file(File(path), height: 200, width: double.infinity, fit: BoxFit.cover, errorBuilder: (c, e, s) => const Icon(Icons.broken_image, size: 50, color: Colors.grey)));
          } else {
            imageWidget = Container(height: 150, decoration: BoxDecoration(color: Colors.grey[200], borderRadius: BorderRadius.circular(12)), child: const Center(child: Icon(Icons.broken_image, size: 50, color: Colors.grey)));
          }
        }

        return AlertDialog(
          title: const Text("Detail Absensi"),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              imageWidget, 
              const SizedBox(height: 20),
              _detailItem("Nama", item['name']),
              _detailItem("Status", item['status']),
              _detailItem("Waktu", DateFormat('dd MMM yyyy, HH:mm').format(DateTime.parse(item['datetime']))),
              const Divider(),
              _detailItem("Lokasi/Ket", item['location'] == "Tidak di lokasi" ? item['keterangan'] : item['location'], isLong: true),
            ],
          ),
          actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text("Tutup"))],
        );
      },
    );
  }

  Future<bool> _confirm(String txt) async { return await showDialog(context: context, builder: (c)=>AlertDialog(title: Text(txt), actions: [TextButton(onPressed: ()=>Navigator.pop(c,false),child:const Text("Batal")), ElevatedButton(onPressed: ()=>Navigator.pop(c,true),style: ElevatedButton.styleFrom(backgroundColor: Colors.red, foregroundColor: Colors.white),child:const Text("Ya"))])) ?? false; }
  void showSnack(String txt, Color c) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(txt), backgroundColor: c, behavior: SnackBarBehavior.floating, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10))));

  // --- WIDGET BUILDERS ---
  Widget _buildBigButton(String label, IconData icon, Color color, VoidCallback onTap) { return ElevatedButton.icon(style: ElevatedButton.styleFrom(backgroundColor: color, foregroundColor: Colors.white, minimumSize: const Size(double.infinity, 55), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)), elevation: 3), icon: Icon(icon), label: Text(label, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)), onPressed: onTap); }
  Widget _buildSmallButton(String label, IconData icon, Color color, VoidCallback onTap) { return ElevatedButton.icon(style: ElevatedButton.styleFrom(backgroundColor: color.withOpacity(0.1), foregroundColor: color, minimumSize: const Size(double.infinity, 45), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12), side: BorderSide(color: color.withOpacity(0.5)))), icon: Icon(icon, size: 18), label: Text(label), onPressed: onTap); }
  Widget _buildAdminMenuCard(String title, String subtitle, IconData icon, Color color, VoidCallback onTap) { return Card(elevation: 2, margin: const EdgeInsets.only(bottom: 16), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(kCardRadius)), child: ListTile(contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10), leading: Container(padding: const EdgeInsets.all(10), decoration: BoxDecoration(color: color.withOpacity(0.1), borderRadius: BorderRadius.circular(12)), child: Icon(icon, color: color)), title: Text(title, style: const TextStyle(fontWeight: FontWeight.bold)), subtitle: Text(subtitle), trailing: const Icon(Icons.arrow_forward_ios, size: 16, color: Colors.grey), onTap: onTap)); }
  Widget _buildStatusBadge(String status) { Color bg, txt; if(status=='Masuk'){bg=Colors.green.shade100;txt=Colors.green.shade800;} else if(status=='Pulang'){bg=Colors.blue.shade100;txt=Colors.blue.shade800;} else if(status=='Alpha'){bg=Colors.red.shade100;txt=Colors.red.shade800;} else {bg=Colors.orange.shade100;txt=Colors.orange.shade800;} return Container(padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5), decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(8)), child: Text(status, style: TextStyle(color: txt, fontSize: 11, fontWeight: FontWeight.bold))); }
  Widget _buildRoleBadge(String role, {bool isLarge = false}) { Color bg = role=='admin'?Colors.orange:Colors.blue; return Container(padding: EdgeInsets.symmetric(horizontal: isLarge?16:10, vertical: isLarge?8:5), decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(20)), child: Text(role.toUpperCase(), style: TextStyle(color: Colors.white, fontSize: isLarge?14:10, fontWeight: FontWeight.bold))); }
  Widget _buildInput(TextEditingController c, String label, IconData icon, {bool enabled=true}) { return TextField(controller: c, enabled: enabled, decoration: InputDecoration(labelText: label, prefixIcon: Icon(icon), border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)), filled: !enabled, fillColor: enabled?null:Colors.grey[100])); }
  Widget _buildJamInput(String label, TextEditingController c) { return Padding(padding: const EdgeInsets.only(bottom: 8.0), child: TextField(controller: c, readOnly: true, decoration: InputDecoration(labelText: label, border: const OutlineInputBorder(), isDense: true, suffixIcon: const Icon(Icons.access_time)), onTap: () async { TimeOfDay? t = await showTimePicker(context: context, initialTime: TimeOfDay(hour: int.parse(c.text.split(":")[0]), minute: int.parse(c.text.split(":")[1]))); if(t!=null) c.text = "${t.hour.toString().padLeft(2,'0')}:${t.minute.toString().padLeft(2,'0')}"; })); }
  Widget _detailItem(String label, String value, {bool isLong=false}) { return Padding(padding: const EdgeInsets.symmetric(vertical: 4), child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [SizedBox(width: 70, child: Text(label, style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.grey))), const Text(": "), Expanded(child: Text(value, style: const TextStyle(fontWeight: FontWeight.w500), maxLines: isLong?5:1, overflow: TextOverflow.ellipsis))])); }
}

// ---------------------------------------------------------------------------
// DATA SOURCE UNTUK TABEL ABSENSI
// ---------------------------------------------------------------------------
class _AttendanceDataSource extends DataTableSource {
  final List<Map<String, dynamic>> _data;
  final BuildContext _context;
  final bool _isAdmin;
  final Function(Map<String, dynamic>) _onView;
  final Function(Map<String, dynamic>) _onDelete;

  _AttendanceDataSource(this._data, this._context, this._isAdmin, this._onView, this._onDelete);

  @override
  DataRow? getRow(int index) {
    if (index >= _data.length) return null;
    final item = _data[index];

    // Logic Badge Warna
    Color badgeColor;
    String status = item['status'];
    if (status == 'Masuk') badgeColor = Colors.green;
    else if (status == 'Pulang') badgeColor = Colors.blue;
    else if (status == 'Alpha') badgeColor = Colors.red;
    else if (status == 'Sakit') badgeColor = Colors.orange;
    else badgeColor = Colors.purple; // Izin

    return DataRow.byIndex(
      index: index,
      cells: [
        DataCell(Text("${index + 1}")),

        // KOLOM PEGAWAI
        DataCell(Row(
          children: [
            CircleAvatar(
              radius: 16,
              backgroundColor: Colors.blue.shade100,
              child: const Icon(Icons.person, size: 18, color: Colors.blue),
            ),
            const SizedBox(width: 12),
            Text(item['name'], style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
          ],
        )),

        // KOLOM STATUS
        DataCell(Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
          decoration: BoxDecoration(color: badgeColor, borderRadius: BorderRadius.circular(20)),
          child: Text(status.toUpperCase(), style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.bold)),
        )),

        DataCell(Text(DateFormat('HH:mm\ndd-MM').format(DateTime.parse(item['datetime'])), style: const TextStyle(fontSize: 12))),
        DataCell(SizedBox(width: 100, child: Text(item['keterangan'] == "-" ? item['location'] : item['keterangan'], maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 11, color: Colors.grey[700])))),

        // KOLOM AKSI
        DataCell(Row(children: [
          IconButton(icon: const Icon(Icons.visibility_outlined, color: Colors.blue), tooltip: "Lihat Detail", onPressed: () => _onView(item)),
          if(_isAdmin) IconButton(icon: const Icon(Icons.delete_outline, color: Colors.red), tooltip: "Hapus Data", onPressed: () => _onDelete(item))
        ])),
      ],
    );
  }

  @override
  bool get isRowCountApproximate => false;
  @override
  int get rowCount => _data.length;
  @override
  int get selectedRowCount => 0;
}