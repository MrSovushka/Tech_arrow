import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../services/api_service.dart';

class DashboardScreen extends StatelessWidget {
  const DashboardScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final api = context.watch<ApiService>();
    return Scaffold(
      appBar: AppBar(title: const Text("SubTracker"), actions: [
        IconButton(icon: const Icon(Icons.logout), onPressed: api.logout)
      ]),
      body: api.subs.isEmpty 
          ? const Center(child: Text("Нет подписок. Нажми + чтобы добавить"))
          : ListView.builder(
              itemCount: api.subs.length,
              itemBuilder: (_, i) {
                final s = api.subs[i];
                return Card(margin: const EdgeInsets.all(8), child: ListTile(
                  leading: CircleAvatar(child: Text(s["name"][0].toUpperCase())),
                  title: Text(s["name"]),
                  subtitle: Text("${s["next_payment"]} · ${s["category"]}"),
                  trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                    Text("${s["amount"]} ${s["currency"]}", style: const TextStyle(fontWeight: FontWeight.bold)),
                    IconButton(icon: const Icon(Icons.delete, color: Colors.red), 
                      onPressed: () => api.deleteSub(s["id"])),
                  ]),
                ));
              },
            ),
      floatingActionButton: FloatingActionButton(
        onPressed: () {
          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("Добавление в разработке")));
        },
        child: const Icon(Icons.add),
      ),
    );
  }
}
