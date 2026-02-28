// class UserModel {
//   String username;
//   String password;
//   String role; // 'admin', 'user', 'sales'
  
//   // Data Tambahan
//   String fullName;
//   String birthPlace;
//   String birthDate;
//   String gender;
//   String address;

//   UserModel({
//     required this.username,
//     required this.password,
//     required this.role,
//     this.fullName = "",
//     this.birthPlace = "",
//     this.birthDate = "",
//     this.gender = "Laki-laki",
//     this.address = "",
//   });
// }

// // Dummy Data
// List<UserModel> users = [
//   UserModel(username: 'admin', password: '123', role: 'admin', fullName: 'Administrator', gender: 'Laki-laki'),
//   UserModel(username: 'user1', password: '123', role: 'user', fullName: 'Budi Santoso', gender: 'Laki-laki', address: 'Jakarta'),
//   UserModel(username: 'user2', password: '123', role: 'user', fullName: 'Siti Aminah', gender: 'Perempuan', address: 'Bandung'),
//   UserModel(username: 'sales1', password: '123', role: 'sales', fullName: 'Doni Sales', gender: 'Laki-laki', address: 'Surabaya'),
// ];

class UserModel {
  String username;
  String password;
  String role; 
  String fullName;
  String birthPlace;
  String birthDate;
  String gender;
  String address;

  UserModel({
    required this.username,
    required this.password,
    required this.role,
    this.fullName = "",
    this.birthPlace = "",
    this.birthDate = "",
    this.gender = "Laki-laki",
    this.address = "",
  });
}

// --- DATA DUMMY GENERATOR (50 User) ---
List<UserModel> users = [
  // 1. Akun Admin Utama
  UserModel(username: 'admin', password: '123', role: 'admin', fullName: 'Super Administrator', gender: 'Laki-laki'),
  
  // 2. Generator 50 Akun Pegawai Dummy
  ...List.generate(50, (index) {
    int i = index + 1;
    String r = 'user';
    // Variasi Role: Kelipatan 10 jadi Admin, Kelipatan 5 jadi Sales
    if (i % 10 == 0) r = 'admin'; 
    else if (i % 5 == 0) r = 'sales';
    
    return UserModel(
      username: 'user$i', 
      password: '123', 
      role: r, 
      fullName: 'Pegawai Dummy $i', 
      gender: i % 2 == 0 ? 'Perempuan' : 'Laki-laki',
      address: 'Jl. Testing No. $i, Kota Dummy',
      birthPlace: 'Jakarta',
      birthDate: '1995-01-01'
    );
  })
];