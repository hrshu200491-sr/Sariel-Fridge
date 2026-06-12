import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:spreadsheet_decoder/spreadsheet_decoder.dart';

void main() {
  runApp(const FridgeKeeperApp());
}

class FridgeKeeperApp extends StatelessWidget {
  const FridgeKeeperApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Sariel与神之冰箱',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xff256f54)),
        scaffoldBackgroundColor: const Color(0xfff6f7f4),
        useMaterial3: true,
      ),
      home: const AppShell(),
    );
  }
}

const ingredientStorageKey = 'fridge_ingredients_v2';
const expenseStorageKey = 'food_expenses_v2';
const legacyIngredientStorageKey = 'fridge_ingredients_v1';
const legacyExpenseStorageKey = 'food_expenses_v1';
const settingsStorageKey = 'fridge_settings_v1';
const storageChannel = MethodChannel('fridge_keeper/storage');

const categories = [
  '肉类',
  '蔬菜',
  '饮品',
  '豆制品',
  '水果',
  '主食',
  '调料',
  '蛋奶',
  '熟食',
  '水产',
  '速冻',
  '半成品',
  '冷冻蔬菜',
  '冰品',
];
const fridgeAreas = ['冷藏', '冷冻', '常温'];
const chilledCategories = ['蔬菜', '水果', '豆制品', '蛋奶', '饮品', '熟食', '调料'];
const frozenCategories = ['肉类', '水产', '速冻', '主食', '半成品', '冷冻蔬菜', '冰品'];
const units = ['个', 'g', 'kg', '盒', '瓶', '袋', '颗', '斤'];
const expenseTypes = ['买菜', '外卖', '下馆子', '奶茶咖啡', '零食'];
const expenseSummaryTypes = ['买菜', '外卖', '下馆子', '饮品零食'];
const inventoryFilters = ['全部', '即将过期', '冷藏', '冷冻', '常温', ...categories];
const inventorySorts = ['按过期时间', '按添加时间', '按分类', '按剩余数量'];

const commonFoods = [
  FoodPreset('鸡蛋', '蛋奶', '个', 21, 8, '冷藏'),
  FoodPreset('牛奶', '饮品', '瓶', 7, 5, '冷藏'),
  FoodPreset('青菜', '蔬菜', '斤', 3, 4, '冷藏'),
  FoodPreset('豆腐', '豆制品', '盒', 2, 3, '冷藏'),
  FoodPreset('鸡胸肉', '肉类', 'g', 5, 12, '冷冻'),
  FoodPreset('番茄', '蔬菜', '个', 5, 5, '冷藏'),
  FoodPreset('苹果', '水果', '个', 10, 6, '冷藏'),
  FoodPreset('面条', '主食', '袋', 180, 8, '常温'),
  FoodPreset('生抽', '调料', '瓶', 365, 12, '常温'),
];

class FoodPreset {
  const FoodPreset(
    this.name,
    this.category,
    this.unit,
    this.defaultShelfDays,
    this.defaultPrice,
    this.defaultArea,
  );

  final String name;
  final String category;
  final String unit;
  final int defaultShelfDays;
  final double defaultPrice;
  final String defaultArea;
}

class Ingredient {
  const Ingredient({
    required this.id,
    required this.name,
    required this.category,
    required this.quantity,
    required this.unit,
    required this.purchaseDate,
    required this.expiryDate,
    required this.price,
    required this.createdAt,
    required this.note,
    required this.location,
    required this.area,
  });

  final String id;
  final String name;
  final String category;
  final double quantity;
  final String unit;
  final DateTime purchaseDate;
  final DateTime expiryDate;
  final double price;
  final DateTime createdAt;
  final String note;
  final String location;
  final String area;

  int get daysLeft {
    final today = DateUtils.dateOnly(DateTime.now());
    final expiry = DateUtils.dateOnly(expiryDate);
    return expiry.difference(today).inDays;
  }

  ExpiryState get state {
    if (daysLeft < 0) return ExpiryState.expired;
    if (daysLeft <= 1) return ExpiryState.urgent;
    if (daysLeft <= 3) return ExpiryState.soon;
    return ExpiryState.normal;
  }

  String get expiryText {
    if (daysLeft < 0) return '已过期 ${daysLeft.abs()} 天';
    if (daysLeft == 0) return '今天过期';
    if (daysLeft == 1) return '明天过期';
    if (daysLeft == 2) return '2 天后过期';
    return '还剩 $daysLeft 天';
  }

  Ingredient copyWith({
    String? name,
    String? category,
    double? quantity,
    String? unit,
    DateTime? purchaseDate,
    DateTime? expiryDate,
    double? price,
    String? note,
    String? location,
    String? area,
  }) {
    return Ingredient(
      id: id,
      name: name ?? this.name,
      category: category ?? this.category,
      quantity: quantity ?? this.quantity,
      unit: unit ?? this.unit,
      purchaseDate: purchaseDate ?? this.purchaseDate,
      expiryDate: expiryDate ?? this.expiryDate,
      price: price ?? this.price,
      createdAt: createdAt,
      note: note ?? this.note,
      location: location ?? this.location,
      area: area ?? this.area,
    );
  }

  Map<String, Object?> toJson() {
    return {
      'id': id,
      'name': name,
      'category': category,
      'quantity': quantity,
      'unit': unit,
      'purchaseDate': purchaseDate.toIso8601String(),
      'expiryDate': expiryDate.toIso8601String(),
      'price': price,
      'createdAt': createdAt.toIso8601String(),
      'note': note,
      'location': location,
      'area': area,
    };
  }

  static Ingredient fromJson(Map<String, Object?> json) {
    final now = DateTime.now();
    return Ingredient(
      id: json['id'] as String? ?? newId(),
      name: json['name'] as String? ?? '',
      category: json['category'] as String? ?? categories.first,
      quantity: (json['quantity'] as num?)?.toDouble() ?? 1,
      unit: json['unit'] as String? ?? units.first,
      purchaseDate:
          DateTime.tryParse(json['purchaseDate'] as String? ?? '') ?? now,
      expiryDate: DateTime.tryParse(json['expiryDate'] as String? ?? '') ?? now,
      price: (json['price'] as num?)?.toDouble() ?? 0,
      createdAt: DateTime.tryParse(json['createdAt'] as String? ?? '') ?? now,
      note: json['note'] as String? ?? '',
      location: json['location'] as String? ?? '',
      area: normalizeArea(
          json['area'] as String?, json['category'] as String? ?? ''),
    );
  }
}

class FoodExpense {
  const FoodExpense({
    required this.id,
    required this.type,
    required this.amount,
    required this.date,
    required this.note,
    required this.category,
    required this.included,
  });

  final String id;
  final String type;
  final double amount;
  final DateTime date;
  final String note;
  final String category;
  final bool included;

  bool get isThisMonth {
    final now = DateTime.now();
    return date.year == now.year && date.month == now.month;
  }

  FoodExpense copyWith({
    String? type,
    double? amount,
    DateTime? date,
    String? note,
    String? category,
    bool? included,
  }) {
    return FoodExpense(
      id: id,
      type: type ?? this.type,
      amount: amount ?? this.amount,
      date: date ?? this.date,
      note: note ?? this.note,
      category: category ?? this.category,
      included: included ?? this.included,
    );
  }

  Map<String, Object?> toJson() {
    return {
      'id': id,
      'type': type,
      'amount': amount,
      'date': date.toIso8601String(),
      'note': note,
      'category': category,
      'included': included,
    };
  }

  static FoodExpense fromJson(Map<String, Object?> json) {
    return FoodExpense(
      id: json['id'] as String? ?? newId(),
      type: json['type'] as String? ?? '买菜',
      amount: (json['amount'] as num?)?.toDouble() ?? 0,
      date: DateTime.tryParse(json['date'] as String? ?? '') ?? DateTime.now(),
      note: json['note'] as String? ?? '',
      category: json['category'] as String? ?? '',
      included: json['included'] as bool? ?? true,
    );
  }
}

class AppSettings {
  const AppSettings({
    required this.reminderDays,
    required this.monthBudget,
    required this.notificationsEnabled,
  });

  final int reminderDays;
  final double monthBudget;
  final bool notificationsEnabled;

  AppSettings copyWith({
    int? reminderDays,
    double? monthBudget,
    bool? notificationsEnabled,
  }) {
    return AppSettings(
      reminderDays: reminderDays ?? this.reminderDays,
      monthBudget: monthBudget ?? this.monthBudget,
      notificationsEnabled: notificationsEnabled ?? this.notificationsEnabled,
    );
  }

  Map<String, Object?> toJson() {
    return {
      'reminderDays': reminderDays,
      'monthBudget': monthBudget,
      'notificationsEnabled': notificationsEnabled,
    };
  }

  static AppSettings fromJson(Map<String, Object?> json) {
    return AppSettings(
      reminderDays: (json['reminderDays'] as num?)?.toInt() ?? 3,
      monthBudget: (json['monthBudget'] as num?)?.toDouble() ?? 1500,
      notificationsEnabled: json['notificationsEnabled'] as bool? ?? true,
    );
  }
}

enum ExpiryState { normal, soon, urgent, expired }

class AppShell extends StatefulWidget {
  const AppShell({super.key});

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  var tabIndex = 0;
  var ingredients = <Ingredient>[];
  var expenses = <FoodExpense>[];
  var settings = const AppSettings(
    reminderDays: 3,
    monthBudget: 1500,
    notificationsEnabled: true,
  );
  var didShowStartupAlert = false;

  @override
  void initState() {
    super.initState();
    _loadAll();
  }

  Future<void> _loadAll() async {
    final rawIngredients = await readLocalString(ingredientStorageKey) ??
        await readLocalString(legacyIngredientStorageKey);
    final rawExpenses = await readLocalString(expenseStorageKey) ??
        await readLocalString(legacyExpenseStorageKey);
    final rawSettings = await readLocalString(settingsStorageKey);

    setState(() {
      if (rawIngredients != null) {
        ingredients = (jsonDecode(rawIngredients) as List<dynamic>)
            .map((item) =>
                Ingredient.fromJson(Map<String, Object?>.from(item as Map)))
            .toList();
      }
      if (rawExpenses != null) {
        expenses = (jsonDecode(rawExpenses) as List<dynamic>)
            .map((item) =>
                FoodExpense.fromJson(Map<String, Object?>.from(item as Map)))
            .toList();
      }
      if (rawSettings != null) {
        settings = AppSettings.fromJson(
          Map<String, Object?>.from(jsonDecode(rawSettings) as Map),
        );
      }
    });

    WidgetsBinding.instance
        .addPostFrameCallback((_) => _showStartupExpiryAlert());
  }

  Future<void> _saveIngredients() async {
    await writeLocalString(
      ingredientStorageKey,
      jsonEncode(ingredients.map((item) => item.toJson()).toList()),
    );
  }

  Future<void> _saveExpenses() async {
    await writeLocalString(
      expenseStorageKey,
      jsonEncode(expenses.map((item) => item.toJson()).toList()),
    );
  }

  Future<void> _saveSettings() async {
    await writeLocalString(settingsStorageKey, jsonEncode(settings.toJson()));
  }

  void _showStartupExpiryAlert() {
    if (didShowStartupAlert || !settings.notificationsEnabled || !mounted)
      return;
    final urgent = ingredients
        .where((item) => item.daysLeft >= 0 && item.daysLeft <= 1)
        .toList();
    if (urgent.isEmpty) return;
    didShowStartupAlert = true;
    final names = urgent.take(3).map((item) => item.name).join('、');
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('快过期提醒'),
        content: Text('$names 快要过期啦，今晚要不要安排掉？'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('知道了')),
        ],
      ),
    );
  }

  void addIngredient(Ingredient ingredient) {
    setState(() {
      ingredients = [ingredient, ...ingredients];
      expenses = [
        FoodExpense(
          id: newId(),
          type: '买菜',
          amount: ingredient.price,
          date: ingredient.purchaseDate,
          note: ingredient.name,
          category: ingredient.category,
          included: true,
        ),
        ...expenses,
      ];
    });
    _saveIngredients();
    _saveExpenses();
  }

  void importIngredients(List<Ingredient> imported) {
    if (imported.isEmpty) return;
    setState(() {
      ingredients = [...imported, ...ingredients];
      expenses = [
        ...imported.map((ingredient) => FoodExpense(
              id: newId(),
              type: '买菜',
              amount: ingredient.price,
              date: ingredient.purchaseDate,
              note: ingredient.name,
              category: ingredient.category,
              included: true,
            )),
        ...expenses,
      ];
    });
    _saveIngredients();
    _saveExpenses();
  }

  void updateIngredient(Ingredient ingredient) {
    setState(() {
      ingredients = ingredients
          .map((item) => item.id == ingredient.id ? ingredient : item)
          .toList();
    });
    _saveIngredients();
  }

  void consumeIngredient(Ingredient ingredient, double amount) {
    final nextQuantity = ingredient.quantity - amount;
    setState(() {
      if (nextQuantity <= 0) {
        ingredients =
            ingredients.where((item) => item.id != ingredient.id).toList();
      } else {
        ingredients = ingredients
            .map((item) => item.id == ingredient.id
                ? item.copyWith(quantity: nextQuantity)
                : item)
            .toList();
      }
    });
    _saveIngredients();
  }

  void deleteIngredient(Ingredient ingredient) {
    final index = ingredients.indexWhere((item) => item.id == ingredient.id);
    if (index < 0) return;
    setState(() => ingredients.removeAt(index));
    _saveIngredients();
    ScaffoldMessenger.of(context)
      ..clearSnackBars()
      ..showSnackBar(
        SnackBar(
          duration: const Duration(seconds: 8),
          content: Text('已删除“${ingredient.name}”'),
          action: SnackBarAction(
            label: '撤销',
            onPressed: () {
              setState(() => ingredients.insert(index, ingredient));
              _saveIngredients();
            },
          ),
        ),
      );
  }

  void addExpense(FoodExpense expense) {
    setState(() => expenses = [expense, ...expenses]);
    _saveExpenses();
  }

  void updateExpense(FoodExpense expense) {
    setState(() {
      expenses = expenses
          .map((item) => item.id == expense.id ? expense : item)
          .toList();
    });
    _saveExpenses();
  }

  void deleteExpense(FoodExpense expense) {
    final index = expenses.indexWhere((item) => item.id == expense.id);
    if (index < 0) return;
    setState(() => expenses.removeAt(index));
    _saveExpenses();
    ScaffoldMessenger.of(context)
      ..clearSnackBars()
      ..showSnackBar(
        SnackBar(
          duration: const Duration(seconds: 8),
          content: Text(
              '已删除“${expense.note.isEmpty ? expense.type : expense.note} ${yuan(expense.amount)}”'),
          action: SnackBarAction(
            label: '撤销',
            onPressed: () {
              setState(() => expenses.insert(index, expense));
              _saveExpenses();
            },
          ),
        ),
      );
  }

  void updateSettings(AppSettings next) {
    setState(() => settings = next);
    _saveSettings();
  }

  String exportShareCode() {
    return createShareCode(ingredients, expenses, settings);
  }

  Future<void> importShareCode(String code) async {
    final data = parseShareCode(code);
    setState(() {
      ingredients = data.ingredients;
      expenses = data.expenses;
      settings = data.settings;
    });
    await _saveIngredients();
    await _saveExpenses();
    await _saveSettings();
  }

  @override
  Widget build(BuildContext context) {
    final pages = [
      HomePage(
        ingredients: ingredients,
        expenses: expenses,
        onAddQuick: addIngredient,
        onOpenAdd: () => setState(() => tabIndex = 2),
        onOpenToday: () => showTodayDialog(context, ingredients),
      ),
      InventoryPage(
        ingredients: ingredients,
        onConsume: consumeIngredient,
        onDelete: deleteIngredient,
        onEdit: updateIngredient,
        onImport: importIngredients,
      ),
      AddIngredientPage(onAdd: addIngredient),
      LedgerPage(
        expenses: expenses,
        onAddExpense: addExpense,
        onUpdateExpense: updateExpense,
        onDeleteExpense: deleteExpense,
      ),
      SettingsPage(
        settings: settings,
        onChanged: updateSettings,
        onExportShareCode: exportShareCode,
        onImportShareCode: importShareCode,
      ),
    ];

    return Scaffold(
      appBar: AppBar(
        title: const Text('Sariel与神之冰箱'),
        backgroundColor: const Color(0xff256f54),
        foregroundColor: Colors.white,
      ),
      body: SafeArea(child: pages[tabIndex]),
      bottomNavigationBar: NavigationBar(
        selectedIndex: tabIndex,
        onDestinationSelected: (index) => setState(() => tabIndex = index),
        destinations: const [
          NavigationDestination(
              icon: Icon(Icons.home_outlined),
              selectedIcon: Icon(Icons.home),
              label: '首页'),
          NavigationDestination(
              icon: Icon(Icons.kitchen_outlined),
              selectedIcon: Icon(Icons.kitchen),
              label: '库存'),
          NavigationDestination(
              icon: Icon(Icons.add_circle_outline),
              selectedIcon: Icon(Icons.add_circle),
              label: '添加'),
          NavigationDestination(
              icon: Icon(Icons.receipt_long_outlined),
              selectedIcon: Icon(Icons.receipt_long),
              label: '账本'),
          NavigationDestination(
              icon: Icon(Icons.person_outline),
              selectedIcon: Icon(Icons.person),
              label: '我的'),
        ],
      ),
    );
  }
}

class HomePage extends StatelessWidget {
  const HomePage({
    super.key,
    required this.ingredients,
    required this.expenses,
    required this.onAddQuick,
    required this.onOpenAdd,
    required this.onOpenToday,
  });

  final List<Ingredient> ingredients;
  final List<FoodExpense> expenses;
  final ValueChanged<Ingredient> onAddQuick;
  final VoidCallback onOpenAdd;
  final VoidCallback onOpenToday;

  @override
  Widget build(BuildContext context) {
    final countedMonth = monthCountedExpenses(expenses);
    final chilled = ingredients.where((item) => item.area == '冷藏').length;
    final frozen = ingredients.where((item) => item.area == '冷冻').length;
    final roomTemp = ingredients.where((item) => item.area == '常温').length;

    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        children: [
          Expanded(
            child: SectionCard(
              title: '首页概览',
              expandChild: true,
              child: Column(
                children: [
                  Expanded(
                    child: ReminderPanel(
                      title: '本月吃饭花费',
                      icon: Icons.payments_outlined,
                      color: const Color(0xff256f54),
                      child: Column(
                        children: [
                          MoneyLine('本月已花', sumExpenses(countedMonth),
                              important: true),
                          MoneyLine(
                              '买菜',
                              sumExpenses(countedMonth
                                  .where((item) => item.type == '买菜'))),
                          MoneyLine(
                              '外卖',
                              sumExpenses(countedMonth
                                  .where((item) => item.type == '外卖'))),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Expanded(
                    child: ReminderPanel(
                      title: '库存概览',
                      icon: Icons.kitchen_outlined,
                      color: const Color(0xffb7791f),
                      child: Column(
                        children: [
                          CountLine('冷藏区', chilled),
                          CountLine('冷冻区', frozen),
                          CountLine('常温', roomTemp),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class InventoryPage extends StatefulWidget {
  const InventoryPage({
    super.key,
    required this.ingredients,
    required this.onConsume,
    required this.onDelete,
    required this.onEdit,
    required this.onImport,
  });

  final List<Ingredient> ingredients;
  final void Function(Ingredient ingredient, double amount) onConsume;
  final ValueChanged<Ingredient> onDelete;
  final ValueChanged<Ingredient> onEdit;
  final ValueChanged<List<Ingredient>> onImport;

  @override
  State<InventoryPage> createState() => _InventoryPageState();
}

class _InventoryPageState extends State<InventoryPage> {
  var filter = '全部';
  var sort = '按过期时间';
  var sideBySide = false;

  @override
  Widget build(BuildContext context) {
    final visible = filteredSortedIngredients(widget.ingredients, filter, sort);
    final chilled = visible.where((item) => item.area == '冷藏').toList();
    final frozen = visible.where((item) => item.area == '冷冻').toList();
    final other = visible.where((item) => item.area == '常温').toList();
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        SectionCard(
          title: '冰箱库存',
          child: Row(
            children: [
              Expanded(
                child: Text(
                  filter == '全部' ? '全部食材' : filter,
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
              IconButton(
                tooltip: '导入 Excel',
                onPressed: () => importExcelIngredients(context),
                icon: const Icon(Icons.add),
              ),
              IconButton(
                tooltip: '布局切换',
                onPressed: () => setState(() => sideBySide = !sideBySide),
                icon: Icon(sideBySide
                    ? Icons.view_agenda_outlined
                    : Icons.view_column_outlined),
              ),
              IconButton(
                tooltip: '筛选',
                onPressed: () => showInventoryFilterPage(
                  context,
                  filter: filter,
                  sort: sort,
                  onChanged: (nextFilter, nextSort) => setState(() {
                    filter = nextFilter;
                    sort = nextSort;
                  }),
                ),
                icon: const Icon(Icons.tune),
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        if (visible.isEmpty)
          const SectionCard(
              title: '库存', child: EmptyText('冰箱还是空的。先添加一个今天买的食材吧。'))
        else
          FridgeInventoryView(
            sideBySide: sideBySide,
            chilled: chilled,
            frozen: frozen,
            other: other,
            onTap: (item) => showIngredientActionPanel(
              context,
              item,
              onEatAll: widget.onDelete,
              onMinusOne: widget.onConsume,
              onMove: widget.onEdit,
            ),
          ),
      ],
    );
  }

  Future<void> importExcelIngredients(BuildContext context) async {
    try {
      final bytes =
          await storageChannel.invokeMethod<Uint8List>('pickExcelFile');
      if (bytes == null) return;
      final imported = parseExcelIngredients(bytes);
      if (!context.mounted) return;
      if (imported.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('没有识别到食材。请确认表头为：食材名称、数量、单位、价格')),
        );
        return;
      }
      widget.onImport(imported);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('已导入 ${imported.length} 个食材')),
      );
    } catch (error) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('导入失败：$error')),
      );
    }
  }
}

class AddIngredientPage extends StatefulWidget {
  const AddIngredientPage({super.key, required this.onAdd});

  final ValueChanged<Ingredient> onAdd;

  @override
  State<AddIngredientPage> createState() => _AddIngredientPageState();
}

class _AddIngredientPageState extends State<AddIngredientPage> {
  var quickMode = true;

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        SegmentedButton<bool>(
          segments: const [
            ButtonSegment(
                value: true, label: Text('快速添加'), icon: Icon(Icons.flash_on)),
            ButtonSegment(
                value: false, label: Text('完整添加'), icon: Icon(Icons.tune)),
          ],
          selected: {quickMode},
          onSelectionChanged: (value) =>
              setState(() => quickMode = value.first),
        ),
        const SizedBox(height: 12),
        SectionCard(
          title: '常买食材',
          child: Wrap(
            spacing: 8,
            runSpacing: 8,
            children: commonFoods.map((preset) {
              return ActionChip(
                label: Text(preset.name),
                onPressed: () => showIngredientEditor(
                  context,
                  preset: preset,
                  quickMode: quickMode,
                  onSave: widget.onAdd,
                ),
              );
            }).toList(),
          ),
        ),
        const SizedBox(height: 12),
        SectionCard(
          title: quickMode ? '快速添加食材' : '完整添加食材',
          child: IngredientForm(
            quickMode: quickMode,
            onSave: widget.onAdd,
          ),
        ),
      ],
    );
  }
}

class LedgerPage extends StatefulWidget {
  const LedgerPage({
    super.key,
    required this.expenses,
    required this.onAddExpense,
    required this.onUpdateExpense,
    required this.onDeleteExpense,
  });

  final List<FoodExpense> expenses;
  final ValueChanged<FoodExpense> onAddExpense;
  final ValueChanged<FoodExpense> onUpdateExpense;
  final ValueChanged<FoodExpense> onDeleteExpense;

  @override
  State<LedgerPage> createState() => _LedgerPageState();
}

class _LedgerPageState extends State<LedgerPage> {
  @override
  Widget build(BuildContext context) {
    final counted = monthCountedExpenses(widget.expenses);
    final recent = [...widget.expenses]
      ..sort((a, b) => b.date.compareTo(a.date));

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        SectionCard(
          title: '本月餐饮统计',
          child: Column(
            children: [
              MoneyLine('本月总花费', sumExpenses(counted), important: true),
              for (final type in expenseSummaryTypes)
                MoneyLine(
                    type,
                    sumExpenses(
                        counted.where((item) => summaryType(item) == type))),
            ],
          ),
        ),
        const SizedBox(height: 12),
        SectionCard(
          title: '分类支出',
          child: Column(
            children: categories.map((category) {
              return MoneyLine(
                  category,
                  sumExpenses(
                      counted.where((item) => item.category == category)));
            }).toList(),
          ),
        ),
        const SizedBox(height: 12),
        SectionCard(
          title: '记一笔',
          child: ExpenseForm(onSave: widget.onAddExpense),
        ),
        const SizedBox(height: 12),
        SectionCard(
          title: '明细列表',
          child: recent.isEmpty
              ? const EmptyText('这个月还没有餐饮记录。买菜或点外卖后，可以顺手记一笔。')
              : Column(
                  children: recent.map((expense) {
                    return ExpenseTile(
                      expense: expense,
                      onEdit: () => showExpenseEditor(
                          context, expense, widget.onUpdateExpense),
                      onDelete: () => confirmExpenseDelete(
                          context, expense, widget.onDeleteExpense),
                    );
                  }).toList(),
                ),
        ),
      ],
    );
  }
}

class SettingsPage extends StatefulWidget {
  const SettingsPage({
    super.key,
    required this.settings,
    required this.onChanged,
    required this.onExportShareCode,
    required this.onImportShareCode,
  });

  final AppSettings settings;
  final ValueChanged<AppSettings> onChanged;
  final String Function() onExportShareCode;
  final Future<void> Function(String code) onImportShareCode;

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  late final budgetController = TextEditingController(
      text: widget.settings.monthBudget.toStringAsFixed(0));

  @override
  void didUpdateWidget(covariant SettingsPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.settings.monthBudget != widget.settings.monthBudget) {
      budgetController.text = widget.settings.monthBudget.toStringAsFixed(0);
    }
  }

  @override
  void dispose() {
    budgetController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        SectionCard(
          title: '过期提醒',
          child: Column(
            children: [
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('打开提醒'),
                subtitle: const Text('第一版为打开 App 时弹窗提醒'),
                value: widget.settings.notificationsEnabled,
                onChanged: (value) => widget.onChanged(
                    widget.settings.copyWith(notificationsEnabled: value)),
              ),
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('提前提醒天数'),
                subtitle: Slider(
                  value: widget.settings.reminderDays.toDouble(),
                  min: 1,
                  max: 7,
                  divisions: 6,
                  label: '${widget.settings.reminderDays} 天',
                  onChanged: (value) => widget.onChanged(
                      widget.settings.copyWith(reminderDays: value.round())),
                ),
                trailing: Text('${widget.settings.reminderDays} 天'),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        SectionCard(
          title: '餐饮预算',
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  controller: budgetController,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                      labelText: '每月预算', prefixText: '¥ '),
                ),
              ),
              const SizedBox(width: 12),
              FilledButton(
                onPressed: () {
                  final budget =
                      double.tryParse(budgetController.text.trim()) ??
                          widget.settings.monthBudget;
                  widget
                      .onChanged(widget.settings.copyWith(monthBudget: budget));
                  ScaffoldMessenger.of(context)
                      .showSnackBar(const SnackBar(content: Text('已保存预算')));
                },
                child: const Text('保存'),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        SectionCard(
          title: '冰箱码',
          child: Column(
            children: [
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.qr_code_2_outlined),
                title: const Text('生成冰箱码'),
                subtitle: const Text('复制给其他用户，对方可导入同一份库存和账本'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () =>
                    showShareCodeDialog(context, widget.onExportShareCode()),
              ),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.input_outlined),
                title: const Text('导入冰箱码'),
                subtitle: const Text('导入后会覆盖当前本机数据'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => showImportShareCodeDialog(
                    context, widget.onImportShareCode),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        SectionCard(
          title: '常用食材管理',
          child: Column(
            children: commonFoods.map((item) {
              return ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(item.name),
                subtitle:
                    Text('${item.category} · 默认 ${item.defaultShelfDays} 天过期'),
                trailing: Text(yuan(item.defaultPrice)),
              );
            }).toList(),
          ),
        ),
      ],
    );
  }
}

class IngredientForm extends StatefulWidget {
  const IngredientForm({
    super.key,
    this.initial,
    this.preset,
    this.quickMode = true,
    required this.onSave,
  });

  final Ingredient? initial;
  final FoodPreset? preset;
  final bool quickMode;
  final ValueChanged<Ingredient> onSave;

  @override
  State<IngredientForm> createState() => _IngredientFormState();
}

class _IngredientFormState extends State<IngredientForm> {
  late final nameController = TextEditingController(
      text: widget.initial?.name ?? widget.preset?.name ?? '');
  late final quantityController =
      TextEditingController(text: trimNumber(widget.initial?.quantity ?? 1));
  late final priceController = TextEditingController(
    text: widget.initial == null
        ? (widget.preset?.defaultPrice.toStringAsFixed(0) ?? '')
        : trimNumber(widget.initial!.price),
  );
  late final noteController =
      TextEditingController(text: widget.initial?.note ?? '');
  late final locationController =
      TextEditingController(text: widget.initial?.location ?? '');
  late var category =
      widget.initial?.category ?? widget.preset?.category ?? categories.first;
  late var area = widget.initial?.area ??
      widget.preset?.defaultArea ??
      normalizeArea(null, category);
  late var unit = widget.initial?.unit ?? widget.preset?.unit ?? units.first;
  late var purchaseDate = widget.initial?.purchaseDate ?? DateTime.now();
  late var expiryDate = widget.initial?.expiryDate ??
      DateTime.now().add(Duration(days: widget.preset?.defaultShelfDays ?? 3));

  @override
  void dispose() {
    nameController.dispose();
    quantityController.dispose();
    priceController.dispose();
    noteController.dispose();
    locationController.dispose();
    super.dispose();
  }

  void submit() {
    final name = nameController.text.trim();
    final quantity = double.tryParse(quantityController.text.trim()) ?? 0;
    final price = double.tryParse(priceController.text.trim()) ?? 0;
    if (name.isEmpty || quantity <= 0) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('请填写食材名称和数量')));
      return;
    }
    widget.onSave(
      Ingredient(
        id: widget.initial?.id ?? newId(),
        name: name,
        category: category,
        quantity: quantity,
        unit: unit,
        purchaseDate: purchaseDate,
        expiryDate: expiryDate,
        price: price,
        createdAt: widget.initial?.createdAt ?? DateTime.now(),
        note: noteController.text.trim(),
        location: locationController.text.trim(),
        area: area,
      ),
    );
    if (widget.initial == null) {
      nameController.clear();
      quantityController.text = '1';
      priceController.clear();
      noteController.clear();
      locationController.clear();
      setState(() {
        category = categories.first;
        area = normalizeArea(null, categories.first);
        unit = units.first;
        purchaseDate = DateTime.now();
        expiryDate = DateTime.now().add(const Duration(days: 3));
      });
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('已添加食材')));
    } else {
      Navigator.pop(context);
    }
  }

  @override
  Widget build(BuildContext context) {
    final full = !widget.quickMode || widget.initial != null;
    return Column(
      children: [
        TextField(
          controller: nameController,
          decoration:
              const InputDecoration(labelText: '食材名称', hintText: '鸡蛋、牛奶、青菜、豆腐'),
        ),
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: quantityController,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: '数量'),
              ),
            ),
            const SizedBox(width: 12),
            SizedBox(
              width: 120,
              child: DropdownButtonFormField<String>(
                initialValue: unit,
                items: units
                    .map((name) =>
                        DropdownMenuItem(value: name, child: Text(name)))
                    .toList(),
                onChanged: (value) => setState(() => unit = value ?? unit),
                decoration: const InputDecoration(labelText: '单位'),
              ),
            ),
          ],
        ),
        DateButton(
            label: '过期日期',
            date: expiryDate,
            onPick: (date) => setState(() => expiryDate = date)),
        TextField(
          controller: priceController,
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(labelText: '价格', prefixText: '¥ '),
        ),
        if (full) ...[
          DropdownButtonFormField<String>(
            initialValue: category,
            items: categories
                .map((name) => DropdownMenuItem(value: name, child: Text(name)))
                .toList(),
            onChanged: (value) => setState(() {
              category = value ?? category;
              area = normalizeArea(area, category);
            }),
            decoration: const InputDecoration(labelText: '分类'),
          ),
          DropdownButtonFormField<String>(
            initialValue: area,
            items: fridgeAreas
                .map((name) => DropdownMenuItem(value: name, child: Text(name)))
                .toList(),
            onChanged: (value) => setState(() => area = value ?? area),
            decoration: const InputDecoration(labelText: '存放区'),
          ),
          DateButton(
              label: '购买日期',
              date: purchaseDate,
              onPick: (date) => setState(() => purchaseDate = date)),
          TextField(
              controller: noteController,
              decoration: const InputDecoration(labelText: '备注，可选')),
          TextField(
              controller: locationController,
              decoration: const InputDecoration(labelText: '存放位置，可选')),
        ],
        const SizedBox(height: 14),
        SizedBox(
          width: double.infinity,
          child: FilledButton.icon(
            onPressed: submit,
            icon: const Icon(Icons.check),
            label: Text(widget.initial == null ? '保存食材' : '保存修改'),
          ),
        ),
      ],
    );
  }
}

class ExpenseForm extends StatefulWidget {
  const ExpenseForm({super.key, this.initial, required this.onSave});

  final FoodExpense? initial;
  final ValueChanged<FoodExpense> onSave;

  @override
  State<ExpenseForm> createState() => _ExpenseFormState();
}

class _ExpenseFormState extends State<ExpenseForm> {
  late final amountController = TextEditingController(
      text: widget.initial == null ? '' : trimNumber(widget.initial!.amount));
  late final noteController =
      TextEditingController(text: widget.initial?.note ?? '');
  late var type = widget.initial?.type ?? '外卖';
  late var category = widget.initial?.category ?? '';
  late var date = widget.initial?.date ?? DateTime.now();
  late var included = widget.initial?.included ?? true;

  @override
  void dispose() {
    amountController.dispose();
    noteController.dispose();
    super.dispose();
  }

  void submit() {
    final amount = double.tryParse(amountController.text.trim()) ?? 0;
    if (amount <= 0) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('请填写金额')));
      return;
    }
    widget.onSave(
      FoodExpense(
        id: widget.initial?.id ?? newId(),
        type: type,
        amount: amount,
        date: date,
        note: noteController.text.trim(),
        category: category,
        included: included,
      ),
    );
    if (widget.initial == null) {
      amountController.clear();
      noteController.clear();
      setState(() {
        type = '外卖';
        category = '';
        date = DateTime.now();
        included = true;
      });
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('已保存这一笔')));
    } else {
      Navigator.pop(context);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        DropdownButtonFormField<String>(
          initialValue: type,
          items: expenseTypes
              .where((item) => item != '买菜')
              .map((name) => DropdownMenuItem(value: name, child: Text(name)))
              .toList(),
          onChanged: (value) => setState(() => type = value ?? type),
          decoration: const InputDecoration(labelText: '类型'),
        ),
        TextField(
          controller: amountController,
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(labelText: '金额', prefixText: '¥ '),
        ),
        DateButton(
            label: '日期',
            date: date,
            onPick: (next) => setState(() => date = next)),
        DropdownButtonFormField<String>(
          initialValue: category.isEmpty ? null : category,
          items: categories
              .map((name) => DropdownMenuItem(value: name, child: Text(name)))
              .toList(),
          onChanged: (value) => setState(() => category = value ?? ''),
          decoration: const InputDecoration(labelText: '关联分类，可选'),
        ),
        TextField(
            controller: noteController,
            decoration: const InputDecoration(labelText: '备注，可选')),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('计入本月统计'),
          subtitle: const Text('关闭后保留记录，但不参与本月花费统计'),
          value: included,
          onChanged: (value) => setState(() => included = value),
        ),
        const SizedBox(height: 12),
        SizedBox(
            width: double.infinity,
            child: FilledButton(
                onPressed: submit,
                child: Text(widget.initial == null ? '保存这一笔' : '保存修改'))),
      ],
    );
  }
}

class FridgeInventoryView extends StatelessWidget {
  const FridgeInventoryView({
    super.key,
    required this.sideBySide,
    required this.chilled,
    required this.frozen,
    required this.other,
    required this.onTap,
  });

  final bool sideBySide;
  final List<Ingredient> chilled;
  final List<Ingredient> frozen;
  final List<Ingredient> other;
  final ValueChanged<Ingredient> onTap;

  @override
  Widget build(BuildContext context) {
    if (sideBySide) {
      return Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: FridgeColumnPanel(
              title: '冷藏',
              icon: Icons.ac_unit,
              items: chilled,
              onTap: onTap,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: FridgeColumnPanel(
              title: '冷冻',
              icon: Icons.severe_cold,
              items: frozen,
              onTap: onTap,
            ),
          ),
        ],
      );
    }

    return Column(
      children: [
        FridgeColumnPanel(
          title: '冷藏',
          icon: Icons.ac_unit,
          items: chilled,
          onTap: onTap,
        ),
        const SizedBox(height: 10),
        FridgeColumnPanel(
          title: '冷冻',
          icon: Icons.severe_cold,
          items: frozen,
          onTap: onTap,
        ),
        if (other.isNotEmpty) ...[
          const SizedBox(height: 10),
          FridgeColumnPanel(
            title: '常温',
            icon: Icons.inventory_2_outlined,
            items: other,
            onTap: onTap,
          ),
        ],
      ],
    );
  }
}

class FridgeColumnPanel extends StatelessWidget {
  const FridgeColumnPanel({
    super.key,
    required this.title,
    required this.icon,
    required this.items,
    required this.onTap,
  });

  final String title;
  final IconData icon;
  final List<Ingredient> items;
  final ValueChanged<Ingredient> onTap;

  @override
  Widget build(BuildContext context) {
    final urgentCount = items.where((item) => item.daysLeft <= 3).length;
    return Card(
      elevation: 0,
      child: Padding(
        padding: const EdgeInsets.all(10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, size: 18, color: const Color(0xff256f54)),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(title,
                      style: const TextStyle(fontWeight: FontWeight.w900)),
                ),
                if (urgentCount > 0)
                  Text('$urgentCount 快过期',
                      style: const TextStyle(
                          color: Color(0xffc05621),
                          fontSize: 12,
                          fontWeight: FontWeight.w800)),
              ],
            ),
            const SizedBox(height: 8),
            if (items.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 18),
                child: Center(
                  child: Text('这里还没有食材',
                      style: Theme.of(context).textTheme.bodySmall),
                ),
              )
            else
              LayoutBuilder(
                builder: (context, constraints) {
                  final columns = constraints.maxWidth > 260 ? 3 : 2;
                  const spacing = 6.0;
                  final tileWidth =
                      (constraints.maxWidth - spacing * (columns - 1)) /
                          columns;
                  return Wrap(
                    spacing: spacing,
                    runSpacing: spacing,
                    children: [
                      for (final item in items)
                        SizedBox(
                          width: tileWidth,
                          height: 42,
                          child: FridgeFoodTile(
                            item: item,
                            onTap: () => onTap(item),
                          ),
                        ),
                    ],
                  );
                },
              ),
          ],
        ),
      ),
    );
  }
}

class FridgeFoodTile extends StatelessWidget {
  const FridgeFoodTile({super.key, required this.item, required this.onTap});

  final Ingredient item;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = stateColor(item.state);
    return InkWell(
      borderRadius: BorderRadius.circular(8),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: color.withValues(alpha: 0.35)),
          color: color.withValues(
              alpha: item.state == ExpiryState.normal ? 0.04 : 0.1),
        ),
        child: Row(
          children: [
            Expanded(
              child: Text(item.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontWeight: FontWeight.w800)),
            ),
          ],
        ),
      ),
    );
  }
}

class InventoryTable extends StatelessWidget {
  const InventoryTable({
    super.key,
    required this.items,
    required this.compact,
    required this.onTap,
  });

  final List<Ingredient> items;
  final bool compact;
  final ValueChanged<Ingredient> onTap;

  @override
  Widget build(BuildContext context) {
    const headerHeight = 34.0;
    final rowHeight = compact ? 38.0 : 44.0;
    return LayoutBuilder(
      builder: (context, constraints) {
        final availableRows =
            ((constraints.maxHeight - headerHeight) / rowHeight).floor();
        final rowCount = availableRows.clamp(1, items.length);
        final shown = items.take(rowCount).toList();
        final hidden = items.length - shown.length;
        return Column(
          children: [
            const InventoryHeaderRow(),
            for (final item in shown)
              SizedBox(
                height: rowHeight,
                child: InventoryDataRow(item: item, onTap: () => onTap(item)),
              ),
            if (hidden > 0)
              Expanded(
                child: Center(
                  child: Text(
                    '还有 $hidden 样未显示，可点右上角筛选',
                    style: Theme.of(context)
                        .textTheme
                        .bodySmall
                        ?.copyWith(color: const Color(0xff6b7280)),
                  ),
                ),
              )
            else
              const Spacer(),
          ],
        );
      },
    );
  }
}

class InventoryHeaderRow extends StatelessWidget {
  const InventoryHeaderRow({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 34,
      decoration: const BoxDecoration(
        color: Color(0xffedf2ef),
        border: Border(bottom: BorderSide(color: Color(0xffd8ded8))),
      ),
      child: const Row(
        children: [
          InventoryCell('食材', flex: 3, bold: true),
          InventoryCell('分类', flex: 2, bold: true),
          InventoryCell('区域', flex: 2, bold: true),
          InventoryCell('状态', flex: 2, bold: true),
        ],
      ),
    );
  }
}

class InventoryDataRow extends StatelessWidget {
  const InventoryDataRow({super.key, required this.item, required this.onTap});

  final Ingredient item;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final badge = expiryBadgeText(item);
    return InkWell(
      onTap: onTap,
      child: Container(
        decoration: const BoxDecoration(
          border: Border(bottom: BorderSide(color: Color(0xffe7ebe7))),
        ),
        child: Row(
          children: [
            InventoryCell(item.name, flex: 3),
            InventoryCell(item.category, flex: 2),
            InventoryCell(item.area, flex: 2),
            Expanded(
              flex: 2,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: badge == null
                      ? const Text('正常',
                          maxLines: 1, overflow: TextOverflow.ellipsis)
                      : ExpiryBadge(text: badge, color: stateColor(item.state)),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class InventoryCell extends StatelessWidget {
  const InventoryCell(this.text,
      {super.key, required this.flex, this.bold = false});

  final String text;
  final int flex;
  final bool bold;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      flex: flex,
      child: Container(
        height: double.infinity,
        alignment: Alignment.centerLeft,
        padding: const EdgeInsets.symmetric(horizontal: 8),
        decoration: const BoxDecoration(
          border: Border(right: BorderSide(color: Color(0xffe2e7e2))),
        ),
        child: Text(
          text,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(fontWeight: bold ? FontWeight.w800 : null),
        ),
      ),
    );
  }
}

class IngredientCard extends StatelessWidget {
  const IngredientCard({
    super.key,
    required this.ingredient,
    required this.onEatAll,
    required this.onEdit,
  });

  final Ingredient ingredient;
  final VoidCallback onEatAll;
  final VoidCallback onEdit;

  @override
  Widget build(BuildContext context) {
    final color = stateColor(ingredient.state);
    final badge = expiryBadgeText(ingredient);
    return Card(
      elevation: 0,
      margin: EdgeInsets.zero,
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onEdit,
        child: Container(
          constraints: const BoxConstraints(minHeight: 108),
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border(left: BorderSide(color: color, width: 4)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Text(
                      ingredient.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontWeight: FontWeight.w800),
                    ),
                  ),
                  if (badge != null) ExpiryBadge(text: badge, color: color),
                ],
              ),
              const SizedBox(height: 5),
              Text(
                  '${trimNumber(ingredient.quantity)}${ingredient.unit}｜${ingredient.expiryText}',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis),
              const Spacer(),
              Row(
                children: [
                  Expanded(
                      child: FilledButton.tonal(
                          onPressed: onEatAll,
                          child: Text(finishText(ingredient)))),
                  const SizedBox(width: 6),
                  Expanded(
                      child: OutlinedButton(
                          onPressed: onEdit, child: const Text('编辑'))),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class FridgeSection extends StatelessWidget {
  const FridgeSection({
    super.key,
    required this.title,
    required this.items,
    required this.subcategories,
    required this.onEatAll,
    required this.onEdit,
  });

  final String title;
  final List<Ingredient> items;
  final List<String> subcategories;
  final ValueChanged<Ingredient> onEatAll;
  final ValueChanged<Ingredient> onEdit;

  @override
  Widget build(BuildContext context) {
    final urgentCount = items.where((item) => item.daysLeft <= 3).length;
    final otherItems =
        items.where((item) => !subcategories.contains(item.category)).toList();
    return SectionCard(
      title: title,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('$title：$urgentCount 个食材快过期',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: urgentCount > 0 ? const Color(0xffc05621) : null)),
          const SizedBox(height: 8),
          if (items.isEmpty)
            const EmptyText('这里还没有食材。')
          else
            ...subcategories.map((category) {
              final sectionItems =
                  items.where((item) => item.category == category).toList();
              if (sectionItems.isEmpty) return const SizedBox.shrink();
              return FridgeShelf(
                  title: category,
                  items: sectionItems,
                  onEatAll: onEatAll,
                  onEdit: onEdit);
            }),
          if (otherItems.isNotEmpty)
            FridgeShelf(
                title: '其他',
                items: otherItems,
                onEatAll: onEatAll,
                onEdit: onEdit),
        ],
      ),
    );
  }
}

class FridgeShelf extends StatelessWidget {
  const FridgeShelf({
    super.key,
    required this.title,
    required this.items,
    required this.onEatAll,
    required this.onEdit,
  });

  final String title;
  final List<Ingredient> items;
  final ValueChanged<Ingredient> onEatAll;
  final ValueChanged<Ingredient> onEdit;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title,
              style: Theme.of(context)
                  .textTheme
                  .labelMedium
                  ?.copyWith(fontWeight: FontWeight.w800)),
          const SizedBox(height: 6),
          GridView.builder(
            itemCount: items.length,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
              maxCrossAxisExtent: 190,
              mainAxisExtent: 122,
              mainAxisSpacing: 8,
              crossAxisSpacing: 8,
            ),
            itemBuilder: (context, index) {
              final item = items[index];
              return IngredientCard(
                ingredient: item,
                onEatAll: () =>
                    confirmIngredientDelete(context, item, onEatAll),
                onEdit: () =>
                    showIngredientEditor(context, item: item, onSave: onEdit),
              );
            },
          ),
        ],
      ),
    );
  }
}

class ExpiryBadge extends StatelessWidget {
  const ExpiryBadge({super.key, required this.text, required this.color});

  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
          color: color.withValues(alpha: 0.14),
          borderRadius: BorderRadius.circular(999)),
      child: Text(text,
          style: TextStyle(
              color: color, fontSize: 11, fontWeight: FontWeight.w800)),
    );
  }
}

class ExpenseTile extends StatelessWidget {
  const ExpenseTile({
    super.key,
    required this.expense,
    required this.onEdit,
    required this.onDelete,
  });

  final FoodExpense expense;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: Icon(expense.included
          ? Icons.receipt_long
          : Icons.visibility_off_outlined),
      title: Text(expense.note.isEmpty ? expense.type : expense.note),
      subtitle: Text(
          '${expense.type} · ${formatDate(expense.date)}${expense.category.isEmpty ? '' : ' · ${expense.category}'}${expense.included ? '' : ' · 不计入统计'}'),
      trailing: Wrap(
        spacing: 2,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Text(yuan(expense.amount),
              style: const TextStyle(fontWeight: FontWeight.w800)),
          IconButton(
              onPressed: onEdit,
              icon: const Icon(Icons.edit_outlined),
              tooltip: '编辑'),
          IconButton(
              onPressed: onDelete,
              icon: const Icon(Icons.delete_outline),
              tooltip: '删除'),
        ],
      ),
    );
  }
}

class ExpiryTile extends StatelessWidget {
  const ExpiryTile({super.key, required this.item});

  final Ingredient item;

  @override
  Widget build(BuildContext context) {
    final color = stateColor(item.state);
    return ListTile(
      contentPadding: EdgeInsets.zero,
      dense: true,
      visualDensity: VisualDensity.compact,
      leading: Icon(Icons.warning_amber_rounded, color: color),
      title: Text(item.name),
      subtitle:
          Text('${trimNumber(item.quantity)}${item.unit} · ${item.expiryText}'),
      trailing: StatusPill(state: item.state),
    );
  }
}

class StatusPill extends StatelessWidget {
  const StatusPill({super.key, required this.state});

  final ExpiryState state;

  @override
  Widget build(BuildContext context) {
    final text = switch (state) {
      ExpiryState.normal => '正常',
      ExpiryState.soon => '即将过期',
      ExpiryState.urgent => '紧急',
      ExpiryState.expired => '已过期',
    };
    final color = stateColor(state);
    return Chip(
      label: Text(text),
      backgroundColor: color.withValues(alpha: 0.12),
      labelStyle: TextStyle(color: color, fontWeight: FontWeight.w700),
      visualDensity: VisualDensity.compact,
    );
  }
}

class FilterSortBar extends StatelessWidget {
  const FilterSortBar({
    super.key,
    required this.filter,
    required this.sort,
    required this.filters,
    required this.sorts,
    required this.onFilterChanged,
    required this.onSortChanged,
  });

  final String filter;
  final String sort;
  final List<String> filters;
  final List<String> sorts;
  final ValueChanged<String> onFilterChanged;
  final ValueChanged<String> onSortChanged;

  @override
  Widget build(BuildContext context) {
    return SectionCard(
      title: '筛选和排序',
      child: Column(
        children: [
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: filters.map((item) {
                return Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                      label: Text(item),
                      selected: filter == item,
                      onSelected: (_) => onFilterChanged(item)),
                );
              }).toList(),
            ),
          ),
          const SizedBox(height: 8),
          DropdownButtonFormField<String>(
            initialValue: sort,
            items: sorts
                .map((item) => DropdownMenuItem(value: item, child: Text(item)))
                .toList(),
            onChanged: (value) => onSortChanged(value ?? sort),
            decoration: const InputDecoration(labelText: '排序方式'),
          ),
        ],
      ),
    );
  }
}

class ReminderPanel extends StatelessWidget {
  const ReminderPanel({
    super.key,
    required this.title,
    required this.icon,
    required this.color,
    required this.child,
  });

  final String title;
  final IconData icon;
  final Color color;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
          color: color.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(12)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            Icon(icon, color: color, size: 20),
            const SizedBox(width: 6),
            Text(title,
                style:
                    const TextStyle(fontSize: 13, fontWeight: FontWeight.w800))
          ]),
          const SizedBox(height: 4),
          child,
        ],
      ),
    );
  }
}

class MoneyLine extends StatelessWidget {
  const MoneyLine(this.label, this.amount, {super.key, this.important = false});

  final String label;
  final double amount;
  final bool important;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label,
              style: important
                  ? const TextStyle(fontWeight: FontWeight.w900)
                  : null),
          Text(yuan(amount),
              style: TextStyle(
                  fontWeight: important ? FontWeight.w900 : FontWeight.w700)),
        ],
      ),
    );
  }
}

class CountLine extends StatelessWidget {
  const CountLine(this.label, this.count, {super.key});

  final String label;
  final int count;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label),
          Text('$count 样', style: const TextStyle(fontWeight: FontWeight.w700)),
        ],
      ),
    );
  }
}

class SectionCard extends StatelessWidget {
  const SectionCard({
    super.key,
    required this.title,
    required this.child,
    this.expandChild = false,
  });

  final String title;
  final Widget child;
  final bool expandChild;

  @override
  Widget build(BuildContext context) {
    return Card(
      elevation: 0,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title,
                style: Theme.of(context)
                    .textTheme
                    .titleMedium
                    ?.copyWith(fontWeight: FontWeight.w800)),
            const SizedBox(height: 10),
            if (expandChild) Expanded(child: child) else child,
          ],
        ),
      ),
    );
  }
}

class EmptyText extends StatelessWidget {
  const EmptyText(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Center(
          child: Text(text, style: Theme.of(context).textTheme.bodyMedium)),
    );
  }
}

class DateButton extends StatelessWidget {
  const DateButton(
      {super.key,
      required this.label,
      required this.date,
      required this.onPick});

  final String label;
  final DateTime date;
  final ValueChanged<DateTime> onPick;

  @override
  Widget build(BuildContext context) {
    return OutlinedButton(
      onPressed: () async {
        final picked = await showDatePicker(
          context: context,
          initialDate: date,
          firstDate: DateTime(2020),
          lastDate: DateTime(2035),
        );
        if (picked != null) onPick(picked);
      },
      child: Text('$label：${formatDate(date)}'),
    );
  }
}

void showConsumeDialog(BuildContext context, Ingredient ingredient,
    void Function(Ingredient, double) onConsume) {
  final controller = TextEditingController(
      text: ingredient.quantity >= 2 ? '1' : trimNumber(ingredient.quantity));
  showDialog<void>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text('减少 ${ingredient.name}'),
      content: TextField(
        controller: controller,
        keyboardType: TextInputType.number,
        decoration: InputDecoration(labelText: '减少数量（${ingredient.unit}）'),
      ),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(context), child: const Text('取消')),
        FilledButton(
          onPressed: () {
            final amount = double.tryParse(controller.text.trim()) ?? 0;
            if (amount > 0) {
              onConsume(ingredient, amount);
              Navigator.pop(context);
            }
          },
          child: const Text('确认'),
        ),
      ],
    ),
  );
}

void showIngredientEditor(
  BuildContext context, {
  Ingredient? item,
  FoodPreset? preset,
  bool quickMode = false,
  required ValueChanged<Ingredient> onSave,
}) {
  showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (context) => Padding(
      padding: EdgeInsets.only(
        left: 16,
        right: 16,
        top: 16,
        bottom: MediaQuery.of(context).viewInsets.bottom + 16,
      ),
      child: SingleChildScrollView(
        child: IngredientForm(
            initial: item,
            preset: preset,
            quickMode: quickMode,
            onSave: onSave),
      ),
    ),
  );
}

void showExpenseEditor(BuildContext context, FoodExpense expense,
    ValueChanged<FoodExpense> onSave) {
  showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (context) => Padding(
      padding: EdgeInsets.only(
        left: 16,
        right: 16,
        top: 16,
        bottom: MediaQuery.of(context).viewInsets.bottom + 16,
      ),
      child: SingleChildScrollView(
          child: ExpenseForm(initial: expense, onSave: onSave)),
    ),
  );
}

void confirmExpenseDelete(BuildContext context, FoodExpense expense,
    ValueChanged<FoodExpense> onDelete) {
  showDialog<void>(
    context: context,
    builder: (context) => AlertDialog(
      title: const Text('删除这笔账？'),
      content: const Text('是否删除这笔账？食材库存不会被删除。'),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(context), child: const Text('取消')),
        FilledButton(
          onPressed: () {
            Navigator.pop(context);
            onDelete(expense);
          },
          child: const Text('删除'),
        ),
      ],
    ),
  );
}

void confirmIngredientDelete(BuildContext context, Ingredient ingredient,
    ValueChanged<Ingredient> onDelete) {
  showDialog<void>(
    context: context,
    builder: (context) => AlertDialog(
      title: const Text('删除库存？'),
      content: const Text('删除食材库存不会删除对应的账本金额。'),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(context), child: const Text('取消')),
        FilledButton(
          onPressed: () {
            Navigator.pop(context);
            onDelete(ingredient);
          },
          child: const Text('删除'),
        ),
      ],
    ),
  );
}

void showTodayDialog(BuildContext context, List<Ingredient> ingredients) {
  final expiring = expiringIngredients(ingredients);
  final names = expiring.take(5).map((item) => item.name).join('、');
  showDialog<void>(
    context: context,
    builder: (context) => AlertDialog(
      title: const Text('今日吃什么'),
      content: Text(expiring.isEmpty
          ? '今天没有快过期食材，可以按心情安排。'
          : '你有 ${expiring.length} 样食材快过期：$names。今天可以优先吃这些。'),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(context), child: const Text('知道了')),
      ],
    ),
  );
}

void showShareCodeDialog(BuildContext context, String code) {
  showDialog<void>(
    context: context,
    builder: (context) => AlertDialog(
      title: const Text('冰箱码'),
      content: TextField(
        controller: TextEditingController(text: code),
        readOnly: true,
        minLines: 4,
        maxLines: 8,
        decoration: const InputDecoration(border: OutlineInputBorder()),
      ),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(context), child: const Text('关闭')),
        FilledButton.icon(
          onPressed: () {
            Clipboard.setData(ClipboardData(text: code));
            Navigator.pop(context);
            ScaffoldMessenger.of(context)
                .showSnackBar(const SnackBar(content: Text('冰箱码已复制')));
          },
          icon: const Icon(Icons.copy),
          label: const Text('复制'),
        ),
      ],
    ),
  );
}

void showImportShareCodeDialog(
  BuildContext context,
  Future<void> Function(String code) onImport,
) {
  final controller = TextEditingController();
  showDialog<void>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: const Text('导入冰箱码'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text('导入后会覆盖当前本机库存、账本和设置。'),
          const SizedBox(height: 10),
          TextField(
            controller: controller,
            minLines: 4,
            maxLines: 8,
            decoration: const InputDecoration(
              border: OutlineInputBorder(),
              hintText: '粘贴冰箱码',
            ),
          ),
        ],
      ),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('取消')),
        FilledButton(
          onPressed: () async {
            final code = controller.text.trim();
            if (code.isEmpty) return;
            try {
              await onImport(code);
              if (!dialogContext.mounted) return;
              Navigator.pop(dialogContext);
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('冰箱码已导入')),
              );
            } catch (error) {
              if (!dialogContext.mounted) return;
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(content: Text('导入失败：$error')),
              );
            }
          },
          child: const Text('确认导入'),
        ),
      ],
    ),
  );
}

void showInventoryFilterPage(
  BuildContext context, {
  required String filter,
  required String sort,
  required void Function(String filter, String sort) onChanged,
}) {
  Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (context) => InventoryFilterPage(
        initialFilter: filter,
        initialSort: sort,
        onChanged: onChanged,
      ),
    ),
  );
}

class InventoryFilterPage extends StatefulWidget {
  const InventoryFilterPage({
    super.key,
    required this.initialFilter,
    required this.initialSort,
    required this.onChanged,
  });

  final String initialFilter;
  final String initialSort;
  final void Function(String filter, String sort) onChanged;

  @override
  State<InventoryFilterPage> createState() => _InventoryFilterPageState();
}

class _InventoryFilterPageState extends State<InventoryFilterPage> {
  late var filter = widget.initialFilter;
  late var sort = widget.initialSort;

  void apply() {
    widget.onChanged(filter, sort);
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('库存筛选'),
        backgroundColor: const Color(0xff256f54),
        foregroundColor: Colors.white,
        actions: [
          TextButton(
            onPressed: apply,
            child: const Text('完成', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('筛选',
                style: Theme.of(context)
                    .textTheme
                    .titleMedium
                    ?.copyWith(fontWeight: FontWeight.w800)),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: inventoryFilters.map((item) {
                return ChoiceChip(
                  label: Text(item),
                  selected: filter == item,
                  onSelected: (_) => setState(() => filter = item),
                );
              }).toList(),
            ),
            const SizedBox(height: 22),
            DropdownButtonFormField<String>(
              initialValue: sort,
              items: inventorySorts
                  .map((item) =>
                      DropdownMenuItem(value: item, child: Text(item)))
                  .toList(),
              onChanged: (value) => setState(() => sort = value ?? sort),
              decoration: const InputDecoration(labelText: '排序方式'),
            ),
            const Spacer(),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: apply,
                icon: const Icon(Icons.check),
                label: const Text('应用筛选'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

void showIngredientActionPanel(
  BuildContext context,
  Ingredient ingredient, {
  required ValueChanged<Ingredient> onEatAll,
  required void Function(Ingredient ingredient, double amount) onMinusOne,
  required ValueChanged<Ingredient> onMove,
}) {
  showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    builder: (context) => Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Align(
            alignment: Alignment.centerLeft,
            child: Text(ingredient.name,
                style: Theme.of(context)
                    .textTheme
                    .titleMedium
                    ?.copyWith(fontWeight: FontWeight.w800)),
          ),
          const SizedBox(height: 12),
          GridView.count(
            crossAxisCount: 3,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 8,
            crossAxisSpacing: 8,
            children: [
              ActionPanelTile(
                icon: Icons.inventory_2_outlined,
                title: '剩余',
                value: '${trimNumber(ingredient.quantity)}${ingredient.unit}',
              ),
              ActionPanelTile(
                icon: Icons.event_available_outlined,
                title: '过期',
                value: ingredient.expiryText,
              ),
              ActionPanelTile(
                icon: Icons.done_all,
                title: '吃完',
                value: '处理库存',
                onTap: () {
                  Navigator.pop(context);
                  confirmIngredientDelete(context, ingredient, onEatAll);
                },
              ),
              ActionPanelTile(
                icon: Icons.exposure_minus_1,
                title: '-1',
                value: '减少一份',
                onTap: () {
                  Navigator.pop(context);
                  onMinusOne(ingredient, 1);
                },
              ),
              ActionPanelTile(
                icon: Icons.ac_unit,
                title: '移到冷藏',
                value: ingredient.area == '冷藏' ? '当前区域' : '迁移',
                onTap: ingredient.area == '冷藏'
                    ? null
                    : () {
                        Navigator.pop(context);
                        onMove(ingredient.copyWith(area: '冷藏'));
                      },
              ),
              ActionPanelTile(
                icon: Icons.severe_cold,
                title: '移到冷冻',
                value: ingredient.area == '冷冻' ? '当前区域' : '迁移',
                onTap: ingredient.area == '冷冻'
                    ? null
                    : () {
                        Navigator.pop(context);
                        onMove(ingredient.copyWith(area: '冷冻'));
                      },
              ),
              ActionPanelTile(
                icon: Icons.inventory_2_outlined,
                title: '移到常温',
                value: ingredient.area == '常温' ? '当前区域' : '迁移',
                onTap: ingredient.area == '常温'
                    ? null
                    : () {
                        Navigator.pop(context);
                        onMove(ingredient.copyWith(area: '常温'));
                      },
              ),
            ],
          ),
        ],
      ),
    ),
  );
}

class ActionPanelTile extends StatelessWidget {
  const ActionPanelTile({
    super.key,
    required this.icon,
    required this.title,
    required this.value,
    this.onTap,
  });

  final IconData icon;
  final String title;
  final String value;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(10),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: const Color(0xffd8ded8)),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, color: const Color(0xff256f54)),
            const SizedBox(height: 6),
            Text(title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style:
                    const TextStyle(fontSize: 12, fontWeight: FontWeight.w800)),
            const SizedBox(height: 2),
            Text(value,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.bodySmall),
          ],
        ),
      ),
    );
  }
}

Ingredient ingredientFromPreset(FoodPreset preset) {
  return Ingredient(
    id: newId(),
    name: preset.name,
    category: preset.category,
    quantity: 1,
    unit: preset.unit,
    purchaseDate: DateTime.now(),
    expiryDate: DateTime.now().add(Duration(days: preset.defaultShelfDays)),
    price: preset.defaultPrice,
    createdAt: DateTime.now(),
    note: '',
    location: '',
    area: preset.defaultArea,
  );
}

List<Ingredient> parseExcelIngredients(List<int> bytes) {
  final decoder = SpreadsheetDecoder.decodeBytes(bytes);
  if (decoder.tables.isEmpty) return [];
  final table = decoder.tables.values.first;
  final rows = table.rows;
  if (rows.isEmpty) return [];

  final headers = <String, int>{};
  for (var i = 0; i < rows.first.length; i++) {
    final header = cellText(rows.first[i]);
    if (header.isNotEmpty) headers[header] = i;
  }

  final nameIndex = headers['食材名称'];
  final quantityIndex = headers['数量'];
  final unitIndex = headers['单位'];
  final priceIndex = headers['价格'];
  if (nameIndex == null ||
      quantityIndex == null ||
      unitIndex == null ||
      priceIndex == null) {
    return [];
  }

  final imported = <Ingredient>[];
  for (final row in rows.skip(1)) {
    final name = cellText(cellAt(row, nameIndex));
    if (name.isEmpty) continue;
    final quantity = parseCellDouble(cellAt(row, quantityIndex));
    if (quantity <= 0) continue;
    final normalized = normalizeImportedQuantity(
      quantity,
      cellText(cellAt(row, unitIndex)),
    );
    final category = inferCategoryFromName(name);
    final shelfDays = inferShelfDays(name, category);
    final now = DateTime.now();
    imported.add(
      Ingredient(
        id: newId(),
        name: name,
        category: category,
        quantity: normalized.quantity,
        unit: normalized.unit,
        purchaseDate: now,
        expiryDate: now.add(Duration(days: shelfDays)),
        price: parseCellDouble(cellAt(row, priceIndex)),
        createdAt: now,
        note: 'Excel 导入',
        location: '',
        area: normalizeArea(null, category),
      ),
    );
  }
  return imported;
}

Object? cellAt(List<dynamic> row, int index) {
  if (index < 0 || index >= row.length) return null;
  return row[index];
}

String cellText(Object? value) {
  if (value == null) return '';
  return value.toString().trim();
}

double parseCellDouble(Object? value) {
  if (value is num) return value.toDouble();
  final text = cellText(value).replaceAll(',', '').replaceAll('￥', '');
  return double.tryParse(text) ?? 0;
}

({double quantity, String unit}) normalizeImportedQuantity(
    double quantity, String unit) {
  final cleaned = unit.trim().toLowerCase();
  if (cleaned == 'kg' || cleaned == '公斤' || cleaned == '千克') {
    return (quantity: quantity * 1000, unit: 'g');
  }
  if (cleaned == 'g' || cleaned == '克') {
    return (quantity: quantity, unit: 'g');
  }
  return (quantity: quantity, unit: unit.isEmpty ? '个' : unit);
}

String inferCategoryFromName(String name) {
  final matched = commonFoods.where((preset) => name.contains(preset.name));
  if (matched.isNotEmpty) return matched.first.category;
  if (containsAny(name, ['猪', '牛', '羊', '鸡肉', '鸡胸', '鸭', '排骨', '肉']))
    return '肉类';
  if (containsAny(name, ['鱼', '虾', '蟹', '贝', '鱿鱼'])) return '水产';
  if (containsAny(name, ['豆腐', '豆干', '豆皮', '豆浆'])) return '豆制品';
  if (containsAny(name, ['鸡蛋', '鸭蛋', '牛奶', '酸奶', '奶酪'])) return '蛋奶';
  if (containsAny(name, ['苹果', '香蕉', '橙', '葡萄', '草莓', '蓝莓', '梨'])) return '水果';
  if (containsAny(name, ['米', '面', '馒头', '包子', '面包', '粉', '饼'])) return '主食';
  if (containsAny(name, ['酱', '盐', '糖', '醋', '油', '料酒', '生抽', '老抽']))
    return '调料';
  if (containsAny(name, ['可乐', '饮料', '咖啡', '茶', '果汁'])) return '饮品';
  if (containsAny(name, ['饺子', '馄饨', '汤圆', '丸子'])) return '速冻';
  return '蔬菜';
}

int inferShelfDays(String name, String category) {
  final matched = commonFoods.where((preset) => name.contains(preset.name));
  if (matched.isNotEmpty) return matched.first.defaultShelfDays;
  return switch (category) {
    '蔬菜' => 3,
    '水果' => 7,
    '豆制品' => 2,
    '蛋奶' => 10,
    '饮品' => 14,
    '肉类' || '水产' => 30,
    '速冻' || '半成品' || '冷冻蔬菜' || '冰品' => 90,
    '主食' => 30,
    '调料' => 180,
    _ => 7,
  };
}

bool containsAny(String text, List<String> keywords) {
  return keywords.any(text.contains);
}

class SharedFridgeData {
  const SharedFridgeData({
    required this.ingredients,
    required this.expenses,
    required this.settings,
  });

  final List<Ingredient> ingredients;
  final List<FoodExpense> expenses;
  final AppSettings settings;
}

String createShareCode(
  List<Ingredient> ingredients,
  List<FoodExpense> expenses,
  AppSettings settings,
) {
  final payload = {
    'version': 1,
    'ingredients': ingredients.map((item) => item.toJson()).toList(),
    'expenses': expenses.map((item) => item.toJson()).toList(),
    'settings': settings.toJson(),
  };
  final encoded = base64Url.encode(utf8.encode(jsonEncode(payload)));
  return 'FK1.$encoded';
}

SharedFridgeData parseShareCode(String code) {
  final trimmed = code.trim();
  final encoded = trimmed.startsWith('FK1.') ? trimmed.substring(4) : trimmed;
  final normalized = encoded.padRight(
    encoded.length + ((4 - encoded.length % 4) % 4),
    '=',
  );
  final raw = utf8.decode(base64Url.decode(normalized));
  final payload = Map<String, Object?>.from(jsonDecode(raw) as Map);
  final ingredients = (payload['ingredients'] as List<dynamic>? ?? [])
      .map(
          (item) => Ingredient.fromJson(Map<String, Object?>.from(item as Map)))
      .toList();
  final expenses = (payload['expenses'] as List<dynamic>? ?? [])
      .map((item) =>
          FoodExpense.fromJson(Map<String, Object?>.from(item as Map)))
      .toList();
  final settings = payload['settings'] == null
      ? const AppSettings(
          reminderDays: 3,
          monthBudget: 1500,
          notificationsEnabled: true,
        )
      : AppSettings.fromJson(
          Map<String, Object?>.from(payload['settings'] as Map),
        );
  return SharedFridgeData(
    ingredients: ingredients,
    expenses: expenses,
    settings: settings,
  );
}

List<Ingredient> expiringIngredients(List<Ingredient> ingredients) {
  return ingredients.where((item) => item.daysLeft <= 3).toList()
    ..sort((a, b) => a.daysLeft.compareTo(b.daysLeft));
}

List<Ingredient> filteredSortedIngredients(
    List<Ingredient> ingredients, String filter, String sort) {
  final filtered = ingredients.where((item) {
    if (filter == '全部') return true;
    if (filter == '即将过期') return item.daysLeft <= 3;
    if (fridgeAreas.contains(filter)) return item.area == filter;
    return item.category == filter;
  }).toList();
  filtered.sort((a, b) {
    return switch (sort) {
      '按添加时间' => b.createdAt.compareTo(a.createdAt),
      '按分类' => a.category.compareTo(b.category),
      '按剩余数量' => a.quantity.compareTo(b.quantity),
      _ => a.daysLeft.compareTo(b.daysLeft),
    };
  });
  return filtered;
}

List<FoodExpense> monthCountedExpenses(List<FoodExpense> expenses) {
  return expenses.where((item) => item.isThisMonth && item.included).toList();
}

String summaryType(FoodExpense expense) {
  if (expense.type == '奶茶咖啡' || expense.type == '零食') return '饮品零食';
  return expense.type;
}

String finishText(Ingredient ingredient) {
  if (ingredient.unit == '瓶') return '喝完';
  return '吃完';
}

String? expiryBadgeText(Ingredient ingredient) {
  if (ingredient.daysLeft < 0) return '已过期';
  if (ingredient.daysLeft == 0) return '今天';
  if (ingredient.daysLeft == 1) return '明天';
  if (ingredient.daysLeft <= 3) return '快过期';
  return null;
}

String normalizeArea(String? area, String category) {
  if (area == '未分类') return '常温';
  if (area != null && fridgeAreas.contains(area)) return area;
  if (frozenCategories.contains(category)) return '冷冻';
  if (chilledCategories.contains(category)) return '冷藏';
  if (category == '肉类' || category == '主食') return '冷冻';
  if (category == '蔬菜' ||
      category == '水果' ||
      category == '豆制品' ||
      category == '饮品' ||
      category == '调料') {
    return '冷藏';
  }
  return '常温';
}

String newId() => DateTime.now().microsecondsSinceEpoch.toString();

String trimNumber(double value) {
  if (value == value.roundToDouble()) return value.toInt().toString();
  return value.toStringAsFixed(2).replaceFirst(RegExp(r'\.?0+$'), '');
}

String formatDate(DateTime date) {
  return '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
}

double sumExpenses(Iterable<FoodExpense> items) {
  return items.fold<double>(0, (sum, item) => sum + item.amount);
}

String yuan(double value) => '¥${trimNumber(value)}';

Color stateColor(ExpiryState state) {
  return switch (state) {
    ExpiryState.normal => const Color(0xff256f54),
    ExpiryState.soon => const Color(0xffb7791f),
    ExpiryState.urgent => const Color(0xffc05621),
    ExpiryState.expired => const Color(0xff6b7280),
  };
}

Future<String?> readLocalString(String key) {
  return storageChannel.invokeMethod<String>('read', {'key': key});
}

Future<void> writeLocalString(String key, String value) async {
  await storageChannel
      .invokeMethod<void>('write', {'key': key, 'value': value});
}
