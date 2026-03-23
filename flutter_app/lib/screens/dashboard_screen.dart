import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../services/api_service.dart';
import 'analytics_screen.dart';
import 'add_sub_screen.dart';
import 'package:intl/intl.dart';

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  int _selectedIndex = 0;

  @override
  Widget build(BuildContext context) {
    final api = context.watch<ApiService>();

    return Scaffold(
      appBar: AppBar(
        title: const Text('SubTracker'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: () => api.fetchSubs(),
          ),
          IconButton(
            icon: const Icon(Icons.logout),
            onPressed: () => _showLogoutDialog(api),
          ),
        ],
      ),
      body: _selectedIndex == 0
      ? _buildSubscriptionsList(api)
      : const AnalyticsScreen(),
      floatingActionButton: _selectedIndex == 0
      ? FloatingActionButton.extended(
        onPressed: () async {
          await Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => const AddSubScreen()),
          );
        },
        icon: const Icon(Icons.add),
        label: const Text('Добавить'),
      )
      : null,
      bottomNavigationBar: NavigationBar(
        selectedIndex: _selectedIndex,
        onDestinationSelected: (index) {
          setState(() => _selectedIndex = index);
          if (index == 1) {
            api.fetchAnalytics();
          }
        },
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.list),
            label: 'Подписки',
          ),
          NavigationDestination(
            icon: Icon(Icons.bar_chart),
            label: 'Аналитика',
          ),
        ],
      ),
    );
  }

  Widget _buildSubscriptionsList(ApiService api) {
    if (api.subs.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
           Icon(Icons.subscriptions, size: 80, color: Colors.grey[400]),
            const SizedBox(height: 16),
            Text(
              'Нет подписок',
              style: TextStyle(fontSize: 20, color: Colors.grey[600], fontWeight: FontWeight.w500),
            ),
            const SizedBox(height: 8),
            Text(
              'Нажмите "Добавить" чтобы создать первую подписку',
              style: TextStyle(color: Colors.grey[500]),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: api.fetchSubs,
      child: ListView.builder(
        padding: const EdgeInsets.all(8),
        itemCount: api.subs.length,
        itemBuilder: (context, index) {
          final sub = api.subs[index];
          final nextPayment = DateTime.parse(sub['next_payment']);
          final daysUntil = nextPayment.difference(DateTime.now()).inDays;

          return Card(
            margin: const EdgeInsets.symmetric(vertical: 4, horizontal: 8),
            child: ListTile(
              leading: CircleAvatar(
                backgroundColor: _getCategoryColor(sub['category']),
                child: Text(
                  sub['name'][0].toUpperCase(),
                  style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
                ),
              ),
              title: Text(
                sub['name'],
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
              subtitle: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const SizedBox(height: 4),
                  Text('${_getCategoryName(sub['category'])} · ${_getPeriodName(sub['period'])}'),
                  if (daysUntil > 0)
                    Text(
                      'Следующий платёж: ${DateFormat('dd.MM.yyyy').format(nextPayment)} (через $daysUntil дн.)',
                      style: TextStyle(
                        color: daysUntil < 7 ? Colors.orange : Colors.grey[600],
                        fontSize: 12,
                      ),
                    ),
                ],
              ),
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        '${NumberFormat('#,##0', 'ru_RU').format(sub['amount'])} ${sub['currency']}',
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 16,
                        ),
                      ),
                      if (sub['period'] == 'yearly')
                        Text(
                          '${NumberFormat('#,##0', 'ru_RU').format(sub['amount'] / 12)} ₽/мес',
                          style: TextStyle(color: Colors.grey[600], fontSize: 12),
                        ),
                    ],
                  ),
                  const SizedBox(width: 8),
                  PopupMenuButton(
                    icon: const Icon(Icons.more_vert),
                    itemBuilder: (context) => [
                      const PopupMenuItem(
                        value: 'edit',
                        child: Row(
                          children: [
                            Icon(Icons.edit, size: 20),
                            SizedBox(width: 8),
                            Text('Редактировать'),
                          ],
                        ),
                      ),
                      const PopupMenuItem(
                        value: 'delete',
                        child: Row(
                          children: [
                            Icon(Icons.delete, size: 20, color: Colors.red),
                            SizedBox(width: 8),
                            Text('Удалить', style: TextStyle(color: Colors.red)),
                          ],
                        ),
                      ),
                    ],
                    onSelected: (value) {
                      if (value == 'edit') {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => AddSubScreen(subscription: sub),
                          ),
                        );
                      } else if (value == 'delete') {
                        _showDeleteDialog(api, sub['id'], sub['name']);
                      }
                    },
                  ),
                ],
              ),
              isThreeLine: true,
            ),
          );
        },
      ),
    );
  }

  void _showDeleteDialog(ApiService api, int id, String name) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Удалить подписку?'),
        content: Text('Вы уверены, что хотите удалить "$name"?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Отмена'),
          ),
          ElevatedButton(
            onPressed: () {
              api.deleteSub(id);
              Navigator.pop(context);
            },
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            child: const Text('Удалить'),
          ),
        ],
      ),
    );
  }

  void _showLogoutDialog(ApiService api) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Выйти?'),
        content: const Text('Вы будете перенаправлены на экран входа'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Отмена'),
          ),
          ElevatedButton(
            onPressed: () {
              api.logout();
              Navigator.pop(context);
            },
            child: const Text('Выйти'),
          ),
        ],
      ),
    );
  }

  Color _getCategoryColor(String category) {
    const colors = {
      'streaming': Colors.red,
      'software': Colors.blue,
      'delivery': Colors.orange,
      'cloud': Colors.purple,
      'music': Colors.pink,
      'games': Colors.green,
      'education': Colors.teal,
    };
    return colors[category] ?? Colors.grey;
  }

  String _getCategoryName(String category) {
    const names = {
      'streaming': 'Стриминг',
      'software': 'ПО',
      'delivery': 'Доставка',
      'cloud': 'Облако',
      'music': 'Музыка',
      'games': 'Игры',
      'education': 'Образование',
      'other': 'Другое',
    };
    return names[category] ?? category;
  }

  String _getPeriodName(String period) {
    return period == 'monthly' ? 'ежемесячно' : 'ежегодно';
  }
}
