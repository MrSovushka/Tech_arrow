import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../services/api_service.dart';
import 'package:intl/intl.dart';

class AddSubScreen extends StatefulWidget {
  final Map<String, dynamic>? subscription;

  const AddSubScreen({super.key, this.subscription});

  @override
  State<AddSubScreen> createState() => _AddSubScreenState();
}

class _AddSubScreenState extends State<AddSubScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameController;
  late final TextEditingController _amountController;
  late final TextEditingController _notesController;

  String _selectedPeriod = 'monthly';
  String _selectedCategory = 'streaming';
  late DateTime _selectedDate;
  bool _isLoading = false;

  final List<String> _periods = ['monthly', 'yearly'];
  final List<String> _categories = [
    'streaming',
    'software',
    'delivery',
    'cloud',
    'music',
    'games',
    'education',
    'other',
  ];

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: widget.subscription?['name'] ?? '');
    _amountController = TextEditingController(text: widget.subscription?['amount']?.toString() ?? '');
    _notesController = TextEditingController(text: widget.subscription?['notes'] ?? '');
    _selectedPeriod = widget.subscription?['period'] ?? 'monthly';
    _selectedCategory = widget.subscription?['category'] ?? 'streaming';
    _selectedDate = widget.subscription?['next_payment'] != null
    ? DateTime.parse(widget.subscription!['next_payment'])
    : DateTime.now().add(const Duration(days: 30));
  }

  @override
  void dispose() {
    _nameController.dispose();
    _amountController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  Future<void> _selectDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate,
      firstDate: DateTime.now(),
      lastDate: DateTime.now().add(const Duration(days: 365 * 5)),
      locale: const Locale('ru', 'RU'),
    );
    if (picked != null && picked != _selectedDate) {
      setState(() => _selectedDate = picked);
    }
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isLoading = true);

    final api = context.read<ApiService>();

    final data = {
      'name': _nameController.text.trim(),
      'amount': double.parse(_amountController.text),
      'currency': 'RUB',
      'period': _selectedPeriod,
      'category': _selectedCategory,
      'next_payment': DateFormat('yyyy-MM-dd').format(_selectedDate),
      'notes': _notesController.text.trim().isEmpty ? null : _notesController.text.trim(),
    };

    try {
      if (widget.subscription != null) {
        await api.updateSub(widget.subscription!['id'], data);
      } else {
        await api.addSub(data);
      }
      if (mounted) Navigator.pop(context);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Ошибка: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isEdit = widget.subscription != null;

    return Scaffold(
      appBar: AppBar(
        title: Text(isEdit ? 'Редактировать подписку' : 'Новая подписка'),
        actions: [
          if (_isLoading)
            const Center(child: Padding(
              padding: EdgeInsets.only(right: 16),
              child: SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2)),
            ))
            else
              IconButton(
                icon: const Icon(Icons.check),
                onPressed: _save,
              ),
        ],
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            TextFormField(
              controller: _nameController,
              decoration: const InputDecoration(
                labelText: 'Название *',
                border: OutlineInputBorder(),
                prefixIcon: Icon(Icons.subscriptions),
              ),
              validator: (value) {
                if (value == null || value.trim().isEmpty) return 'Введите название';
            return null;
              },
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _amountController,
              decoration: const InputDecoration(
                labelText: 'Стоимость (₽) *',
                border: OutlineInputBorder(),
                prefixIcon: Icon(Icons.money),
              ),
              keyboardType: TextInputType.number,
              validator: (value) {
                if (value == null || value.isEmpty) return 'Введите стоимость';
            if (double.tryParse(value) == null) return 'Некорректное число';
            if (double.parse(value) <= 0) return 'Сумма должна быть больше 0';
            return null;
              },
            ),
            const SizedBox(height: 16),
            DropdownButtonFormField<String>(
              value: _selectedPeriod,
              decoration: const InputDecoration(
                labelText: 'Период оплаты',
                border: OutlineInputBorder(),
                prefixIcon: Icon(Icons.calendar_today),
              ),
              items: _periods.map((period) {
                final label = period == 'monthly' ? 'Ежемесячно' : 'Ежегодно';
              return DropdownMenuItem(value: period, child: Text(label));
              }).toList(),
              onChanged: (value) => setState(() => _selectedPeriod = value!),
            ),
            const SizedBox(height: 16),
            DropdownButtonFormField<String>(
              value: _selectedCategory,
              decoration: const InputDecoration(
                labelText: 'Категория',
                border: OutlineInputBorder(),
                prefixIcon: Icon(Icons.category),
              ),
              items: _categories.map((category) {
                return DropdownMenuItem(value: category, child: Text(_getCategoryName(category)));
              }).toList(),
              onChanged: (value) => setState(() => _selectedCategory = value!),
            ),
            const SizedBox(height: 16),
            ListTile(
              leading: const Icon(Icons.event),
              title: const Text('Дата следующего платежа'),
              subtitle: Text(
                DateFormat('dd MMMM yyyy', 'ru_RU').format(_selectedDate),
              ),
              onTap: _selectDate,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
                side: BorderSide(color: Colors.grey[300]!),
              ),
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _notesController,
              decoration: const InputDecoration(
                labelText: 'Заметки',
                border: OutlineInputBorder(),
                prefixIcon: Icon(Icons.note),
              ),
              maxLines: 3,
            ),
            const SizedBox(height: 32),
            ElevatedButton.icon(
              onPressed: _isLoading ? null : _save,
              icon: Icon(isEdit ? Icons.save : Icons.add),
              label: Text(isEdit ? 'Сохранить изменения' : 'Добавить подписку'),
              style: ElevatedButton.styleFrom(
                padding: const EdgeInsets.symmetric(vertical: 16),
              ),
            ),
          ],
        ),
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
