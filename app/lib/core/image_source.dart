// Gambar dari file perangkat (galeri, kamera, atau file PC) maupun dari link
// Foto diperkecil lalu disimpan sebagai data URI base64 di SQLite, jadi tidak butuh server upload
// Rujukan: https://pub.dev/packages/image_picker

import 'dart:convert';
import 'dart:typed_data';

import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

// Batas ukuran foto setelah dikompres agar database tidak membengkak
const maxImageBytes = 1500 * 1024;

// Mengecek apakah sumber gambar berupa data URI
bool isDataImage(String? src) => src != null && src.startsWith('data:image');

// Membuka galeri atau kamera lalu mengembalikan gambar sebagai data URI
Future<String?> pickImageAsDataUri(ImageSource source) async {
  final file = await ImagePicker().pickImage(source: source, maxWidth: 800, maxHeight: 800, imageQuality: 75);
  if (file == null) return null;
  final bytes = await file.readAsBytes();
  if (bytes.length > maxImageBytes) throw ImageTooLargeException();
  return 'data:${_mimeOf(bytes)};base64,${base64Encode(bytes)}';
}

// Menebak jenis gambar dari beberapa byte pertama
String _mimeOf(Uint8List b) {
  if (b.length > 3 && b[0] == 0x89 && b[1] == 0x50) return 'image/png';
  if (b.length > 3 && b[0] == 0x47 && b[1] == 0x49) return 'image/gif';
  if (b.length > 11 && b[8] == 0x57 && b[9] == 0x45) return 'image/webp';
  return 'image/jpeg';
}

class ImageTooLargeException implements Exception {
  // Pesan error saat foto terlalu besar
  @override
  String toString() => 'Foto terlalu besar, pilih foto lain (maks. 1,5 MB setelah dikompres)';
}

// Cache hasil decode base64 supaya tidak di-decode ulang setiap rebuild
final _decoded = <int, Uint8List>{};

// Mengambil isi byte dari data URI
Uint8List _bytesOf(String dataUri) {
  final key = dataUri.hashCode;
  final cached = _decoded[key];
  if (cached != null) return cached;
  if (_decoded.length > 60) _decoded.clear();
  return _decoded[key] = base64Decode(dataUri.substring(dataUri.indexOf(',') + 1));
}

// Menampilkan gambar dari data URI atau link, dengan gambar pengganti bila gagal
Widget imageFromSource(String src, {required Widget fallback, BoxFit fit = BoxFit.cover}) {
  if (isDataImage(src)) {
    try {
      return Image.memory(_bytesOf(src), fit: fit, gaplessPlayback: true, errorBuilder: (_, _, _) => fallback);
    } on FormatException {
      return fallback;
    }
  }
  return Image.network(src, fit: fit, errorBuilder: (_, _, _) => fallback);
}

// Menampilkan pilihan kamera atau galeri lalu mengembalikan data URI
Future<String?> showImageSourcePicker(BuildContext context) async {
  final source = await showModalBottomSheet<ImageSource>(
    context: context,
    showDragHandle: true,
    builder: (ctx) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ListTile(
            leading: const Icon(Icons.photo_library_outlined),
            title: const Text('Pilih dari galeri / file'),
            onTap: () => Navigator.pop(ctx, ImageSource.gallery),
          ),
          ListTile(
            leading: const Icon(Icons.photo_camera_outlined),
            title: const Text('Ambil dengan kamera'),
            onTap: () => Navigator.pop(ctx, ImageSource.camera),
          ),
          const SizedBox(height: 8),
        ],
      ),
    ),
  );
  if (source == null) return null;
  return pickImageAsDataUri(source);
}
