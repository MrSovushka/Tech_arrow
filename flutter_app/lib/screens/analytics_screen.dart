import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:fl_chart/fl_chart.dart';
import '../services/api_service.dart';
import 'package:intl/intl.dart';

class AnalyticsScreen extends StatefulWidget {
  const AnalyticsScreen({super.key});

  @override
  State<AnalyticsScreen> createState() => _AnalyticsScreenState();
}

class _AnalyticsScreenState extends State<AnalyticsScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<ApiService>().fetchAnalytics();
    });
  }

  @override
  Widget build(BuildContext context) {
    final api = context.watch<ApiService>();
    final analytics = api.analytics;

    if (analytics.isEmpty) {
      return const Center(child: CircularProgressIndicator());
    }

    final monthlyTotal = (analytics['monthly_total'] ?? 0).toDouble();
    final yearlyTotal = (analytics['yearly_total'] ?? 0).toDouble();
    final byCategory = Map<String, dynamic>.from(analytics['by_category'] ?? {});
    final count = analytics['subscriptions_count'] ?? 0;

    final colors = [
      Colors.blue,
      Colors.red,
      Colors.green,
      Colors.orange,
      Colors.purple,
      Colors.teal,
      Colors.pink,
      Colors.indigo,
    ];

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Заголовок
          const Text(
            'Аналитика',
            style: TextStyle(fontSize: 28, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 8),
          Text(
            'Всего подписок: $count',
            style: TextStyle(fontSize: 16, color: Colors.grey[600]),
          ),
          const SizedBox(height: 24),

          // Карточки с итогами
          Row(
            children: [
              Expanded(
                child: _buildSummaryCard(
                  'В месяц',
                  '${NumberFormat('#,##0', 'ru_RU').format(monthlyTotal)} ₽',
                  Colors.blue,
                  Icons.calendar_today,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _buildSummaryCard(
                  'В год',
                  '${NumberFormat('#,##0', 'ru_RU').format(yearlyTotal)} ₽',
                  Colors.green,
                  Icons.trending_up,
                ),
              ),
            ],
          ),
          const SizedBox(height: 24),

          // Прогноз
          _buildForecastCard(monthlyTotal, yearlyTotal),
          const SizedBox(height: 24),

          // Круговая диаграмма
          if (byCategory.isNotEmpty) ...[
            const Text(
              'По категориям',
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 16),
            SizedBox(
              height: 250,
              child: PieChart(
                PieChartData(
                  sections: byCategory.entries.toList().asMap().entries.map((entry) {
                    final index = entry.key;
                    final category = entry.value.key;
                    final value = entry.value.value as double;

                    return PieChartSectionData(
                      value: value,
                      title: '${NumberFormat('#,##0', 'ru_RU').format(value)} ₽',
                      color: colors[index % colors.length],
                      radius: 80,
                      titleStyle: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                      ),
                    );
                  }).toList(),
                  sectionsSpace: 2,
                  centerSpaceRadius: 40,
                ),
              ),
            ),
            const SizedBox(height: 24),

            // Список по категориям
            ...byCategory.entries.map((entry) => Card(
              child: ListTile(
                leading: CircleAvatar(
                  backgroundColor: colors[entry.key.hashCode % colors.length],
                  child: Text(
                    entry.key[0].toUpperCase(),
                    style: const TextStyle(color: Colors.white, fontSize: 12),
                  ),
                ),
                title: Text(_getCategoryName(entry.key)),
                subtitle: Text('Ежемесячно: ${NumberFormat('#,##0', 'ru_RU').format(entry.value)} ₽'),
                trailing: Text(
                  '${((entry.value as double) / monthlyTotal * 100).toStringAsFixed(1)}%',
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
              ),
            )),
          ] else
          const Center(
            child: Padding(
              padding: EdgeInsets.all(32),
              child: Text('Добавьте подписки для просмотра аналитики'),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSummaryCard(String label, String value, Color color, IconData icon) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: color.withOpacity(0.1),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: color.withOpacity(0.3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: color, size: 28),
          const SizedBox(height: 12),
          Text(
            label,
            style: TextStyle(color: Colors.grey[700], fontSize: 14),
          ),
          const SizedBox(height: 4),
          Text(
            value,
            style: TextStyle(
              color: color,
              fontSize: 24,
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildForecastCard(double monthly, double yearly) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.analytics, color: Colors.deepPurple),
                const SizedBox(width: 8),
                const Text(
                  'Прогноз расходов',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                ),
              ],
            ),
            const SizedBox(height: 16),
            _buildForecastRow('За 3 месяца', '${NumberFormat('#,##0', 'ru_RU').format(monthly * 3)} ₽'),
            _buildForecastRow('За 6 месяцев', '${NumberFormat('#,##0', 'ru_RU').format(monthly * 6)} ₽'),
            _buildForecastRow('За год', '${NumberFormat('#,##0', 'ru_RU').format(yearly)} ₽'),
            _buildForecastRow('За 3 года', '${NumberFormat('#,##0', 'ru_RU').format(yearly * 3)} ₽'),
          ],
        ),
      ),
    );
  }

  Widget _buildForecastRow(String period, String amount) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(period, style: const TextStyle(fontSize: 14)),
          Text(amount, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
        ],
      ),
    );
  }

  String _getCategoryName(String category) {
    const names = {
      'streaming': 'Стриминг',
      'software': 'ПО и сервисы',
      'delivery': 'Доставка',
      'cloud': 'Облачные хранилища',
      'music': 'Музыка',
      'games': 'Игры',
      'education': 'Образование',
      'other': 'Другое',
    };
    return names[category] ?? category;
  }
}
