import 'package:flutter/material.dart';

class KosDetailPage extends StatelessWidget {
  const KosDetailPage({super.key, required this.kosId, this.kos});
  final String kosId;
  final Map<String, dynamic>? kos;

  @override
  Widget build(BuildContext context) {
    final data = kos;
    return Scaffold(
      appBar: AppBar(title: Text(data?['name']?.toString() ?? 'Detail Kos')),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.home_work, size: 64, color: Colors.indigo),
              const SizedBox(height: 16),
              if (data != null) ...[
                Text(
                  data['name']?.toString() ?? '-',
                  style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 8),
                Text('Alamat: ${data['address'] ?? '-'}'),
                const SizedBox(height: 4),
                Text('Harga: Rp ${data['price'] ?? 0} / bulan'),
                const SizedBox(height: 8),
              ] else
                const Text(
                  'Dibuka dari Push Notification!',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                ),
              const SizedBox(height: 8),
              Text(
                'Kos ID: $kosId',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
