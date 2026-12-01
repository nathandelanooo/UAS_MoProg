import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/theme.dart';
import '../../data/app_preferences.dart';
import '../../state/app_state.dart';
import '../../widgets/common.dart';

class SplashScreen extends StatelessWidget {
  const SplashScreen({super.key});

  // Menampilkan logo saat aplikasi dibuka
  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      backgroundColor: AppColors.onyx,
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ShopYuLogo(size: 56, color: Colors.white, horizontal: false),
            SizedBox(height: 10),
            Text('Belanja jadi lebih mudah', style: TextStyle(color: AppColors.nectarine)),
            SizedBox(height: 40),
            SizedBox(
              width: 24,
              height: 24,
              child: CircularProgressIndicator(strokeWidth: 2.4, color: AppColors.nectarine),
            ),
          ],
        ),
      ),
    );
  }
}

class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});
  // Membuat state OnboardingScreen
  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final _ctrl = PageController();
  int _page = 0;

  static const _pages = [
    (
      Icons.storefront_outlined,
      'Temukan produk favoritmu',
      'Ribuan produk fashion, sepatu, tas, dan elektronik dari toko terpercaya.',
    ),
    (
      Icons.local_shipping_outlined,
      'Checkout cepat & aman',
      'Banyak pilihan pengiriman dan pembayaran: transfer bank, e-wallet, kartu, atau COD.',
    ),
    (
      Icons.sell_outlined,
      'Mulai berjualan',
      'Buka toko sendiri, kelola produk, dan proses pesanan langsung dari aplikasi.',
    ),
  ];

  // Membersihkan controller saat layar ditutup
  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  // Menampilkan halaman pengenalan aplikasi
  @override
  Widget build(BuildContext context) {
    final last = _page == _pages.length - 1;
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: Column(
              children: [
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton(
                    onPressed: () => context.read<AuthState>().finishOnboarding(),
                    child: const Text('Lewati', style: TextStyle(color: AppColors.muted)),
                  ),
                ),
                Expanded(
                  child: PageView.builder(
                    controller: _ctrl,
                    itemCount: _pages.length,
                    onPageChanged: (i) => setState(() => _page = i),
                    itemBuilder: (_, i) {
                      final (icon, title, sub) = _pages[i];
                      return Padding(
                        padding: const EdgeInsets.all(32),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Container(
                              width: 200,
                              height: 200,
                              decoration: const BoxDecoration(color: AppColors.oceanic, shape: BoxShape.circle),
                              child: Icon(icon, size: 96, color: AppColors.nectarine),
                            ),
                            const SizedBox(height: 40),
                            Text(
                              title,
                              textAlign: TextAlign.center,
                              style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700),
                            ),
                            const SizedBox(height: 12),
                            Text(
                              sub,
                              textAlign: TextAlign.center,
                              style: const TextStyle(color: AppColors.muted, height: 1.5),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                ),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    for (var i = 0; i < _pages.length; i++)
                      AnimatedContainer(
                        duration: const Duration(milliseconds: 200),
                        margin: const EdgeInsets.symmetric(horizontal: 3),
                        width: i == _page ? 22 : 8,
                        height: 8,
                        decoration: BoxDecoration(
                          color: i == _page ? AppColors.nectarine : AppColors.border,
                          borderRadius: BorderRadius.circular(4),
                        ),
                      ),
                  ],
                ),
                Padding(
                  padding: const EdgeInsets.all(24),
                  child: FilledButton(
                    onPressed: () => last
                        ? context.read<AuthState>().finishOnboarding()
                        : _ctrl.nextPage(duration: const Duration(milliseconds: 300), curve: Curves.easeOut),
                    child: Text(last ? 'Mulai Sekarang' : 'Lanjut'),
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

// Layar login dan daftar dalam satu halaman
class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});
  // Membuat state LoginScreen
  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _register = false;
  bool _obscure = true;
  bool _busy = false;
  bool _rememberEmail = false;

  // Mengisi email yang diingat saat layar dibuka
  @override
  void initState() {
    super.initState();
    // Baca email yang diingat dari SharedPreferences
    context.read<AppPreferences>().getRememberedEmail().then((email) {
      if (email != null && mounted) {
        setState(() {
          _email.text = email;
          _rememberEmail = true;
        });
      }
    });
  }

  // Membersihkan controller saat layar ditutup
  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  // Memproses login atau daftar
  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    setState(() => _busy = true);
    final auth = context.read<AuthState>();
    // Simpan atau hapus email sesuai checkbox Ingat email saya
    await context.read<AppPreferences>().setRememberedEmail(_rememberEmail ? _email.text.trim() : null);
    if (!mounted) return;
    await runAction(
      context,
      () => _register
          ? auth.register(_name.text.trim(), _email.text.trim(), _password.text)
          : auth.login(_email.text.trim(), _password.text),
    );
    if (mounted) setState(() => _busy = false);
  }

  // Menampilkan form login atau daftar
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Form(
                key: _form,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Center(child: ShopYuLogo(size: 44, horizontal: false)),
                    const SizedBox(height: 32),
                    Text(
                      _register ? 'Buat Akun Baru' : 'Masuk ke Akun Anda',
                      textAlign: TextAlign.center,
                      style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 4),
                    const Text(
                      'Belanja lebih mudah dan aman',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: AppColors.muted, fontSize: 13),
                    ),
                    const SizedBox(height: 24),
                    if (_register) ...[
                      TextFormField(
                        controller: _name,
                        textInputAction: TextInputAction.next,
                        decoration: const InputDecoration(
                          hintText: 'Nama lengkap',
                          prefixIcon: Icon(Icons.person_outline, size: 20),
                        ),
                        validator: (v) => (v ?? '').trim().length < 2 ? 'Nama wajib diisi' : null,
                      ),
                      const SizedBox(height: 12),
                    ],
                    TextFormField(
                      key: const Key('email'),
                      controller: _email,
                      keyboardType: TextInputType.emailAddress,
                      textInputAction: TextInputAction.next,
                      decoration: const InputDecoration(
                        hintText: 'Email',
                        prefixIcon: Icon(Icons.mail_outline, size: 20),
                      ),
                      validator: (v) =>
                          RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch((v ?? '').trim()) ? null : 'Email tidak valid',
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      key: const Key('password'),
                      controller: _password,
                      obscureText: _obscure,
                      onFieldSubmitted: (_) => _submit(),
                      decoration: InputDecoration(
                        hintText: 'Password',
                        prefixIcon: const Icon(Icons.lock_outline, size: 20),
                        suffixIcon: IconButton(
                          icon: Icon(_obscure ? Icons.visibility_outlined : Icons.visibility_off_outlined, size: 20),
                          onPressed: () => setState(() => _obscure = !_obscure),
                        ),
                      ),
                      validator: (v) => (v ?? '').length < (_register ? 6 : 1)
                          ? (_register ? 'Minimal 6 karakter' : 'Password wajib diisi')
                          : null,
                    ),
                    if (!_register)
                      Row(
                        children: [
                          // Nilai checkbox disimpan ke SharedPreferences saat login
                          Checkbox(
                            key: const Key('rememberEmail'),
                            value: _rememberEmail,
                            activeColor: AppColors.oceanic,
                            visualDensity: VisualDensity.compact,
                            onChanged: (v) => setState(() => _rememberEmail = v ?? false),
                          ),
                          GestureDetector(
                            onTap: () => setState(() => _rememberEmail = !_rememberEmail),
                            child: const Text('Ingat email saya', style: TextStyle(fontSize: 12.5)),
                          ),
                          const Spacer(),
                          TextButton(
                            onPressed: () => showMessage(context, 'Hubungi Pusat Bantuan untuk reset password.'),
                            child: const Text(
                              'Lupa password?',
                              style: TextStyle(color: AppColors.oceanic, fontSize: 12.5),
                            ),
                          ),
                        ],
                      )
                    else
                      const SizedBox(height: 16),
                    FilledButton(
                      onPressed: _busy ? null : _submit,
                      child: _busy
                          ? const SizedBox(
                              width: 22,
                              height: 22,
                              child: CircularProgressIndicator(strokeWidth: 2.4, color: Colors.white),
                            )
                          : Text(_register ? 'Daftar' : 'Masuk'),
                    ),
                    const SizedBox(height: 20),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          _register ? 'Sudah punya akun? ' : 'Belum punya akun? ',
                          style: const TextStyle(fontSize: 13, color: AppColors.muted),
                        ),
                        GestureDetector(
                          onTap: () => setState(() => _register = !_register),
                          child: Text(
                            _register ? 'Masuk' : 'Daftar',
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: AppColors.oceanic,
                              decoration: TextDecoration.underline,
                            ),
                          ),
                        ),
                      ],
                    ),
                    if (!_register) ...[
                      const SizedBox(height: 16),
                      const Text(
                        'Demo: nathan@shopyu.id (pembeli) · store@shopyu.id (penjual)\nadmin@shopyu.id (admin) · Password: password123',
                        textAlign: TextAlign.center,
                        style: TextStyle(fontSize: 11, color: AppColors.muted),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class RoleScreen extends StatefulWidget {
  const RoleScreen({super.key});
  // Membuat state RoleScreen
  @override
  State<RoleScreen> createState() => _RoleScreenState();
}

class _RoleScreenState extends State<RoleScreen> {
  late String _role = context.read<AuthState>().user?.role ?? 'buyer';
  bool _busy = false;

  // Membuat kartu pilihan peran
  Widget _option(String role, IconData icon, String title, String subtitle) {
    final selected = _role == role;
    return GestureDetector(
      onTap: () => setState(() => _role = role),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: selected ? AppColors.oceanic : AppColors.border, width: selected ? 2 : 1),
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: AppColors.nectarine.withValues(alpha: 0.3),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(icon, color: AppColors.onyx),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15)),
                  const SizedBox(height: 2),
                  Text(subtitle, style: const TextStyle(fontSize: 12, color: AppColors.muted)),
                ],
              ),
            ),
            Icon(
              selected ? Icons.check_circle : Icons.radio_button_unchecked,
              color: selected ? AppColors.oceanic : AppColors.border,
            ),
          ],
        ),
      ),
    );
  }

  // Menampilkan pilihan peran pembeli atau penjual
  @override
  Widget build(BuildContext context) {
    final auth = context.read<AuthState>();
    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: false,
        actions: [
          TextButton(
            onPressed: auth.logout,
            child: const Text('Keluar', style: TextStyle(color: AppColors.muted)),
          ),
        ],
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 440),
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text(
                    'Pilih Jenis Akun',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'Gunakan aplikasi sesuai kebutuhan Anda',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: AppColors.muted, fontSize: 13),
                  ),
                  const SizedBox(height: 32),
                  _option('buyer', Icons.shopping_cart_outlined, 'Pembeli', 'Belanja produk dari berbagai toko'),
                  const SizedBox(height: 14),
                  _option('seller', Icons.storefront_outlined, 'Penjual', 'Kelola toko dan jual produk Anda'),
                  const Spacer(),
                  CtaButton(
                    label: 'Lanjut',
                    loading: _busy,
                    onPressed: () async {
                      setState(() => _busy = true);
                      await runAction(context, () => auth.chooseRole(_role));
                      if (mounted) setState(() => _busy = false);
                    },
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
