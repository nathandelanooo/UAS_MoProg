// Mengubah angka menjadi format Rupiah, contoh 1300000 menjadi Rp 1.300.000
String rupiah(num value) {
  final digits = value.round().abs().toString();
  final buf = StringBuffer();
  for (var i = 0; i < digits.length; i++) {
    if (i > 0 && (digits.length - i) % 3 == 0) buf.write('.');
    buf.write(digits[i]);
  }
  return '${value < 0 ? '-' : ''}Rp ${buf.toString()}';
}

const _months = ['Jan', 'Feb', 'Mar', 'Apr', 'Mei', 'Jun', 'Jul', 'Agu', 'Sep', 'Okt', 'Nov', 'Des'];

// Mengubah waktu ISO menjadi tanggal singkat, contoh 21 Jan 2026
String shortDate(String? iso) {
  final d = DateTime.tryParse(iso ?? '')?.toLocal();
  if (d == null) return '-';
  return '${d.day} ${_months[d.month - 1]} ${d.year}';
}

// Mengubah waktu ISO menjadi tanggal dan jam
String dateTime(String? iso) {
  final d = DateTime.tryParse(iso ?? '')?.toLocal();
  if (d == null) return '-';
  // Menambah nol di depan angka satu digit
  String two(int n) => n.toString().padLeft(2, '0');
  return '${shortDate(iso)}, ${two(d.hour)}:${two(d.minute)}';
}

const orderStatusLabel = {
  'new': 'Baru',
  'processing': 'Diproses',
  'shipped': 'Dikirim',
  'completed': 'Selesai',
  'cancelled': 'Dibatalkan',
};

const returnStatusLabel = {
  'requested': 'Diajukan',
  'escalated': 'Ditinjau Admin',
  'approved': 'Disetujui',
  'rejected': 'Ditolak',
  'shipped': 'Dikirim Balik',
  'received': 'Diterima Penjual',
  'refunded': 'Dana Dikembalikan',
};
