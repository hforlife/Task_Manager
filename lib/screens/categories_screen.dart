import 'package:flutter/material.dart';

import '../database/database_helper.dart';
import '../models/category_model.dart';
import '../services/notification_service.dart';

class CategoriesScreen extends StatefulWidget {
  const CategoriesScreen({super.key});

  @override
  State<CategoriesScreen> createState() => _CategoriesScreenState();
}

class _CategoriesScreenState extends State<CategoriesScreen> {
  List<TaskCategory> _categories = const [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final values = await DatabaseHelper.instance.getCategories();
    if (mounted) setState(() => _categories = values);
  }

  Future<void> _edit([TaskCategory? category]) async {
    final name = TextEditingController(text: category?.name);
    final icon = TextEditingController(text: category?.icon ?? '📌');
    var selectedColor = category?.color ?? 0xFF006B54;
    const palette = [
      0xFF006B54,
      0xFF2563EB,
      0xFF7C3AED,
      0xFFDB2777,
      0xFFDC2626,
      0xFFF59E0B,
      0xFF64748B,
    ];
    final accepted = await showDialog<bool>(
      context: context,
      builder: (context) => StatefulBuilder(builder: (context, setDialogState) => AlertDialog(
            title: Text(category == null ? 'Nouvelle catégorie' : 'Modifier la catégorie'),
            content: Column(mainAxisSize: MainAxisSize.min, children: [
              TextField(controller: name, autofocus: true, decoration: const InputDecoration(labelText: 'Nom')),
              const SizedBox(height: 12),
              TextField(controller: icon, maxLength: 2, decoration: const InputDecoration(labelText: 'Icône ou emoji')),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                children: palette.map((color) => ChoiceChip(
                      selected: selectedColor == color,
                      showCheckmark: selectedColor == color,
                      avatar: CircleAvatar(backgroundColor: Color(color)),
                      label: const SizedBox.shrink(),
                      onSelected: (_) => setDialogState(() => selectedColor = color),
                    )).toList(),
              ),
            ]),
            actions: [
              TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Annuler')),
              FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Enregistrer')),
            ],
          )),
    );
    if (accepted != true || name.text.trim().isEmpty) return;
    final value = TaskCategory(
      id: category?.id,
      name: name.text.trim(),
      icon: icon.text.trim().isEmpty ? '📌' : icon.text.trim(),
      color: selectedColor,
      createdAt: category?.createdAt ?? DateTime.now(),
    );
    if (category == null) {
      await DatabaseHelper.instance.insertCategory(value);
    } else {
      await DatabaseHelper.instance.updateCategory(value);
    }
    await NotificationService.instance.updateWidget();
    await _load();
  }

  Future<void> _delete(TaskCategory category) async {
    final accepted = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Supprimer cette catégorie ?'),
        content: Text('Les tâches « ${category.name} » seront conservées sans catégorie.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Annuler')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Supprimer')),
        ],
      ),
    );
    if (accepted == true) {
      await DatabaseHelper.instance.deleteCategory(category.id!);
      await NotificationService.instance.updateWidget();
      await _load();
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Catégories')),
        floatingActionButton: FloatingActionButton.extended(
          onPressed: _edit,
          icon: const Icon(Icons.add_rounded),
          label: const Text('Ajouter'),
        ),
        body: _categories.isEmpty
            ? const Center(child: Text('Aucune catégorie'))
            : ListView.separated(
                padding: const EdgeInsets.all(16),
                itemCount: _categories.length,
                separatorBuilder: (_, __) => const SizedBox(height: 8),
                itemBuilder: (context, index) {
                  final category = _categories[index];
                  return Card(
                    child: ListTile(
                      leading: CircleAvatar(
                        backgroundColor: Color(category.color).withOpacity(.15),
                        child: Text(category.icon),
                      ),
                      title: Text(category.name, style: const TextStyle(fontWeight: FontWeight.w700)),
                      onTap: () => _edit(category),
                      trailing: IconButton(
                        tooltip: 'Supprimer',
                        icon: const Icon(Icons.delete_outline_rounded),
                        onPressed: () => _delete(category),
                      ),
                    ),
                  );
                },
              ),
      );
}
