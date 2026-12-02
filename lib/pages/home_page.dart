import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../services/auth_service.dart';
import '../services/kos_service.dart';
import '../services/notification_service.dart';
import '../services/profile_service.dart';
import '../widgets/role_guard.dart';
import 'kos_detail_page.dart';
import 'login_page.dart';

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  late Future<UserProfile?> _profileFuture;
  late Future<List<Map<String, dynamic>>> _kosFuture;
  final KosService _kosService = KosService();
  String _searchQuery = '';
  bool _onlyMyKos = false;

  @override
  void initState() {
    super.initState();
    _loadData();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      await NotificationService.instance.init();
      await NotificationService.instance.setupInteractedMessage();
    });
  }

  void _loadData() {
    _profileFuture = ProfileService().getMyProfile();
    _kosFuture = _kosService.fetchAll();
  }

  void _refreshData() {
    setState(_loadData);
  }

  void _showSnack(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  Future<void> _logout() async {
    await AuthService.instance.logout();
    if (!mounted) return;
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => const LoginPage()),
      (route) => false,
    );
  }

  Future<void> _showKosFormDialog({Map<String, dynamic>? existing}) async {
    final isEdit = existing != null;
    final nameC = TextEditingController(text: existing?['name']?.toString() ?? '');
    final addrC = TextEditingController(text: existing?['address']?.toString() ?? '');
    final priceC = TextEditingController(
      text: existing?['price'] != null ? existing!['price'].toString() : '',
    );
    var saving = false;

    await showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: Text(isEdit ? 'Edit Kos' : 'Tambah Kos Baru'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: nameC,
                decoration: const InputDecoration(labelText: 'Nama Kos'),
              ),
              TextField(
                controller: addrC,
                decoration: const InputDecoration(labelText: 'Alamat'),
              ),
              TextField(
                controller: priceC,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'Harga (Rp)'),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: saving ? null : () => Navigator.pop(ctx),
              child: const Text('Batal'),
            ),
            FilledButton(
              onPressed: saving
                  ? null
                  : () async {
                      final name = nameC.text.trim();
                      if (name.isEmpty) {
                        _showSnack('Nama kos wajib diisi');
                        return;
                      }
                      setDialogState(() => saving = true);
                      final navigator = Navigator.of(ctx);
                      try {
                        final values = {
                          'name': name,
                          'address': addrC.text.trim(),
                          'price': int.tryParse(priceC.text.trim()) ?? 0,
                        };
                        if (isEdit) {
                          final ok = await _kosService.update(
                            existing['id'].toString(),
                            values,
                          );
                          if (!ok) {
                            _showSnack('Gagal mengubah data (ditolak RLS).');
                            setDialogState(() => saving = false);
                            return;
                          }
                          _showSnack('Data kos berhasil diperbarui.');
                        } else {
                          await _kosService.add(
                            name: name,
                            address: addrC.text.trim(),
                            price: int.tryParse(priceC.text.trim()) ?? 0,
                          );
                          _showSnack('Data kos berhasil ditambahkan.');
                        }
                        if (navigator.canPop()) navigator.pop();
                        _refreshData();
                      } on PostgrestException catch (e) {
                        _showSnack('Gagal menyimpan (${e.code}): ${e.message}');
                        if (ctx.mounted) setDialogState(() => saving = false);
                      } catch (e) {
                        _showSnack('Gagal menyimpan data: $e');
                        if (ctx.mounted) setDialogState(() => saving = false);
                      }
                    },
              child: saving
                  ? const SizedBox(
                      height: 16,
                      width: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Text('Simpan'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _deleteKos(String id) async {
    try {
      final ok = await _kosService.delete(id);
      if (ok) {
        _showSnack('Kos berhasil dihapus.');
        _refreshData();
      } else {
        _showSnack('Gagal menghapus (ditolak RLS).');
      }
    } on PostgrestException catch (e) {
      _showSnack('Gagal menghapus (${e.code}): ${e.message}');
    } catch (e) {
      _showSnack('Gagal menghapus data: $e');
    }
  }

  Future<void> _runSecurityTest(
    String targetKosId,
    String targetOwnerId,
  ) async {
    bool updated = false;
    bool deleted = false;
    bool spoofedInsertBlocked = false;
    String insertDetail = '';

    try {
      updated = await _kosService.update(
        targetKosId,
        {'name': 'HACKED BY OTHER USER'},
      );
    } catch (_) {}

    try {
      deleted = await _kosService.delete(targetKosId);
    } catch (_) {}

    try {
      await Supabase.instance.client.from('kos').insert({
        'owner_id': targetOwnerId,
        'name': 'Kos Palsu RLS Test',
        'address': 'Test',
        'price': 0,
      });
      insertDetail = 'FAIL (Berhasil insert atas nama user lain!)';
    } on PostgrestException catch (e) {
      spoofedInsertBlocked = true;
      insertDetail = 'PASS (Ditolak RLS: ${e.code ?? e.message})';
    } catch (e) {
      spoofedInsertBlocked = true;
      insertDetail = 'PASS (Ditolak: $e)';
    }

    if (!mounted) return;
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Hasil Security Testing (RLS)'),
        content: Text(
          '1. Coba UPDATE data user lain:\n'
          '   ${updated ? "FAIL (Berhasil diubah!)" : "PASS (Ditolak oleh RLS)"}\n\n'
          '2. Coba DELETE data user lain:\n'
          '   ${deleted ? "FAIL (Berhasil dihapus!)" : "PASS (Ditolak oleh RLS)"}\n\n'
          '3. Coba INSERT atas nama user lain:\n'
          '   ${spoofedInsertBlocked ? insertDetail : insertDetail}',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('OK')),
        ],
      ),
    );
  }

  void _showTokenDialog() async {
    final token =
        await NotificationService.instance.getToken() ?? 'Token belum tersedia';
    if (!mounted) return;
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('FCM Device Token'),
        content: SelectableText(token),
        actions: [
          TextButton(
            onPressed: () {
              Clipboard.setData(ClipboardData(text: token));
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Token disalin ke clipboard!')),
              );
              Navigator.pop(ctx);
            },
            child: const Text('Salin'),
          ),
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Tutup')),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final currentUserId = AuthService.instance.currentUser?.id ?? '';

    return FutureBuilder<UserProfile?>(
      future: _profileFuture,
      builder: (context, snap) {
        if (snap.connectionState != ConnectionState.done) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }
        final p = snap.data;
        if (snap.hasError || p == null) {
          return const Scaffold(
            body: Center(child: Text('Gagal memuat profil')),
          );
        }
        return Scaffold(
          appBar: AppBar(
            title: Text('KosFinder (${p.role})'),
            actions: [
              IconButton(
                tooltip: 'Lihat FCM Token',
                icon: const Icon(Icons.notifications_active),
                onPressed: _showTokenDialog,
              ),
              IconButton(
                tooltip: 'Refresh',
                icon: const Icon(Icons.refresh),
                onPressed: _refreshData,
              ),
              IconButton(
                tooltip: 'Logout',
                icon: const Icon(Icons.logout),
                onPressed: _logout,
              ),
            ],
          ),
          body: RefreshIndicator(
            onRefresh: () async => _refreshData(),
            child: ListView(
              children: [
                ListTile(
                  leading: const Icon(Icons.person),
                  title: Text(p.name.isEmpty ? p.email : p.name),
                  subtitle: Text('${p.email} • Role: ${p.role.toUpperCase()}'),
                ),
                const Divider(),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text(
                            'Daftar Kos Tersedia',
                            style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                          ),
                          RoleGuard(
                            role: p.role,
                            allowed: const ['owner', 'admin'],
                            child: FilterChip(
                              label: const Text('Kos Saya'),
                              selected: _onlyMyKos,
                              onSelected: (v) => setState(() => _onlyMyKos = v),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      TextField(
                        decoration: const InputDecoration(
                          hintText: 'Cari nama atau alamat kos...',
                          prefixIcon: Icon(Icons.search),
                          border: OutlineInputBorder(),
                          isDense: true,
                        ),
                        onChanged: (val) => setState(() => _searchQuery = val),
                      ),
                    ],
                  ),
                ),
                FutureBuilder<List<Map<String, dynamic>>>(
                  future: _kosFuture,
                  builder: (context, kosSnap) {
                    if (kosSnap.connectionState != ConnectionState.done) {
                      return const Center(
                        child: Padding(
                          padding: EdgeInsets.all(20),
                          child: CircularProgressIndicator(),
                        ),
                      );
                    }
                    if (kosSnap.hasError) {
                      return Padding(
                        padding: const EdgeInsets.all(16),
                        child: Card(
                          color: Colors.red.shade50,
                          child: Padding(
                            padding: const EdgeInsets.all(16),
                            child: Text(
                              'Gagal memuat data kos:\n${kosSnap.error}',
                              style: TextStyle(color: Colors.red.shade900),
                            ),
                          ),
                        ),
                      );
                    }
                    final q = _searchQuery.trim().toLowerCase();
                    final items = (kosSnap.data ?? []).where((kos) {
                      if (_onlyMyKos && kos['owner_id'] != currentUserId) {
                        return false;
                      }
                      if (q.isEmpty) return true;
                      final name = (kos['name'] ?? '').toString().toLowerCase();
                      final addr = (kos['address'] ?? '').toString().toLowerCase();
                      return name.contains(q) || addr.contains(q);
                    }).toList();

                    if (items.isEmpty) {
                      return const Center(
                        child: Padding(
                          padding: EdgeInsets.all(20),
                          child: Text('Belum ada data kos.'),
                        ),
                      );
                    }
                    return ListView.builder(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      itemCount: items.length,
                      itemBuilder: (context, i) {
                        final kos = items[i];
                        final isMine = kos['owner_id'] == currentUserId;
                        final canManage = isMine || p.isAdmin;
                        return Card(
                          margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                          child: ListTile(
                            onTap: () => Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) => KosDetailPage(
                                  kosId: kos['id'].toString(),
                                  kos: kos,
                                ),
                              ),
                            ),
                            leading: Icon(
                              Icons.home,
                              color: isMine ? Colors.green : Colors.grey,
                            ),
                            title: Text(kos['name'] ?? '-'),
                            subtitle: Text(
                              '${kos['address'] ?? '-'} • Rp ${kos['price'] ?? 0}\n'
                              'Owner: ${isMine ? "Milik Anda" : "User Lain"}',
                            ),
                            trailing: canManage
                                ? Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      IconButton(
                                        tooltip: 'Edit Kos',
                                        icon: const Icon(Icons.edit, color: Colors.indigo),
                                        onPressed: () =>
                                            _showKosFormDialog(existing: kos),
                                      ),
                                      IconButton(
                                        tooltip: 'Hapus Kos',
                                        icon: const Icon(Icons.delete, color: Colors.red),
                                        onPressed: () =>
                                            _deleteKos(kos['id'].toString()),
                                      ),
                                    ],
                                  )
                                : IconButton(
                                    tooltip: 'Uji RLS (Bypass Test)',
                                    icon: const Icon(
                                      Icons.security,
                                      color: Colors.orange,
                                    ),
                                    onPressed: () => _runSecurityTest(
                                      kos['id'].toString(),
                                      kos['owner_id'].toString(),
                                    ),
                                  ),
                          ),
                        );
                      },
                    );
                  },
                ),
              ],
            ),
          ),
          floatingActionButton: RoleGuard(
            role: p.role,
            allowed: const ['owner', 'admin'],
            child: FloatingActionButton.extended(
              onPressed: () => _showKosFormDialog(),
              icon: const Icon(Icons.add_home),
              label: const Text('Tambah Kos'),
            ),
          ),
        );
      },
    );
  }
}
