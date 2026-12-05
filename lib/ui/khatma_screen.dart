import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../core/arabic.dart';
import '../core/constants.dart';
import '../data/models.dart';
import '../data/user_store.dart';
import 'reader_screen.dart';
import 'widgets.dart';

class KhatmaScreen extends StatefulWidget {
  const KhatmaScreen({super.key});

  @override
  State<KhatmaScreen> createState() => _KhatmaScreenState();
}

class _KhatmaScreenState extends State<KhatmaScreen> {
  final TextEditingController _start = TextEditingController(text: '1');
  final TextEditingController _end =
      TextEditingController(text: '${AppConstants.totalPages}');
  int _pagesPerDay = 20;
  DateTime _startDate = DateTime.now();

  @override
  void dispose() {
    _start.dispose();
    _end.dispose();
    super.dispose();
  }

  int get _startPage =>
      (int.tryParse(_start.text.trim()) ?? 1).clamp(1, AppConstants.totalPages);
  int get _endPage => (int.tryParse(_end.text.trim()) ?? AppConstants.totalPages)
      .clamp(_startPage, AppConstants.totalPages);
  int get _total => _endPage - _startPage + 1;
  int get _days => (_total / _pagesPerDay).ceil();

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _startDate,
      firstDate: DateTime(2020),
      lastDate: DateTime.now().add(const Duration(days: 365 * 3)),
    );
    if (picked != null) setState(() => _startDate = picked);
  }

  Future<void> _create() async {
    final store = context.read<UserStore>();
    final plan = KhatmaPlan(
      startPage: _startPage,
      endPage: _endPage,
      pagesPerDay: _pagesPerDay,
      startDate: _startDate,
      readPages: {},
    );
    await store.saveKhatma(plan);
    if (mounted) showAppSnack(context, 'تم إنشاء خطة الختمة');
  }

  Future<void> _reset() async {
    final store = context.read<UserStore>();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: const Text('إنهاء الختمة؟'),
        content: const Text('سيتم حذف تقدم الختمة الحالية.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog, false),
            child: const Text('إلغاء'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialog, true),
            child: const Text('إنهاء'),
          ),
        ],
      ),
    );
    if (confirmed == true) await store.clearKhatma();
  }

  void _openPage(int page) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ReaderScreen(initialPage: page),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<UserStore>();
    final plan = store.khatma;
    return Scaffold(
      appBar: AppBar(
        title: const Text('الختمة'),
        actions: [
          if (plan != null)
            IconButton(
              tooltip: 'إنهاء الختمة',
              onPressed: _reset,
              icon: const Icon(Icons.delete_outline),
            ),
        ],
      ),
      body: plan == null ? _buildForm(context) : _buildPlan(context, store, plan),
    );
  }

  Widget _buildForm(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final target = _startDate.add(Duration(days: _days == 0 ? 0 : _days - 1));
    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 14, 18, 28),
      children: [
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Icon(Icons.event_available_outlined, color: scheme.primary),
                  const SizedBox(width: 10),
                  Text(
                    'خطة ختمة جديدة',
                    style: Theme.of(context)
                        .textTheme
                        .titleMedium
                        ?.copyWith(fontWeight: FontWeight.bold),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                'حدّد نطاق الصفحات وعدد الصفحات اليومية، وسنحسب لك المدة المتوقعة.',
                style: Theme.of(context)
                    .textTheme
                    .bodySmall
                    ?.copyWith(color: scheme.onSurfaceVariant),
              ),
              const SizedBox(height: 18),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _start,
                      keyboardType: TextInputType.number,
                      onChanged: (_) => setState(() {}),
                      decoration: const InputDecoration(labelText: 'من صفحة'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: TextField(
                      controller: _end,
                      keyboardType: TextInputType.number,
                      onChanged: (_) => setState(() {}),
                      decoration: const InputDecoration(labelText: 'إلى صفحة'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              DropdownButtonFormField<int>(
                initialValue: _pagesPerDay,
                decoration: const InputDecoration(
                  labelText: 'الصفحات يوميًا',
                ),
                items: [
                  for (final value in const [1, 2, 4, 5, 10, 15, 20, 30])
                    DropdownMenuItem(
                      value: value,
                      child: Text('${arabicDigits(value)} صفحة'),
                    ),
                ],
                onChanged: (value) {
                  if (value != null) setState(() => _pagesPerDay = value);
                },
              ),
              const SizedBox(height: 14),
              OutlinedButton.icon(
                onPressed: _pickDate,
                icon: const Icon(Icons.calendar_today_outlined),
                label: Text(
                  'تاريخ البدء: ${arabicDigits(_startDate.year)}/'
                  '${arabicDigits(_startDate.month)}/'
                  '${arabicDigits(_startDate.day)}',
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        AppCard(
          color: scheme.primaryContainer.withValues(alpha: 0.45),
          child: Column(
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: [
                  _PreviewStat(
                    label: 'الصفحات',
                    value: arabicDigits(_total),
                  ),
                  _PreviewStat(
                    label: 'المدة',
                    value: '${arabicDigits(_days)} يوم',
                  ),
                  _PreviewStat(
                    label: 'الانتهاء',
                    value:
                        '${arabicDigits(target.year)}/${arabicDigits(target.month)}/${arabicDigits(target.day)}',
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        FilledButton.icon(
          onPressed: _create,
          icon: const Icon(Icons.flag_outlined),
          label: const Text('ابدأ الختمة'),
          style: FilledButton.styleFrom(
            minimumSize: const Size.fromHeight(52),
          ),
        ),
      ],
    );
  }

  Widget _buildPlan(BuildContext context, UserStore store, KhatmaPlan plan) {
    final scheme = Theme.of(context).colorScheme;
    final unread = <int>[];
    for (var page = plan.startPage; page <= plan.endPage; page++) {
      if (!plan.readPages.contains(page)) unread.add(page);
    }
    final today = unread.take(plan.pagesPerDay).toList();
    final progress = plan.progress.clamp(0.0, 1.0);

    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 14, 18, 28),
      children: [
        AppCard(
          child: Column(
            children: [
              SizedBox(
                width: 140,
                height: 140,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    SizedBox(
                      width: 140,
                      height: 140,
                      child: CircularProgressIndicator(
                        value: progress,
                        strokeWidth: 10,
                        backgroundColor:
                            scheme.outlineVariant.withValues(alpha: 0.25),
                      ),
                    ),
                    Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          '${(progress * 100).round()}%',
                          style: Theme.of(context)
                              .textTheme
                              .headlineSmall
                              ?.copyWith(fontWeight: FontWeight.bold),
                        ),
                        Text(
                          '${arabicDigits(plan.readCount)} / ${arabicDigits(plan.totalPages)}',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              Text(
                plan.remaining == 0
                    ? 'أتممت الختمة، تقبّل الله!'
                    : 'بقي ${arabicDigits(plan.remaining)} صفحة',
                style: Theme.of(context)
                    .textTheme
                    .titleMedium
                    ?.copyWith(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 4),
              Text(
                '${arabicDigits(plan.pagesPerDay)} صفحة يوميًا · '
                'الانتهاء المتوقع ${arabicDigits(plan.targetDate.year)}/'
                '${arabicDigits(plan.targetDate.month)}/'
                '${arabicDigits(plan.targetDate.day)}',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        if (unread.isNotEmpty) ...[
          SectionHeader(
            title: 'ورد اليوم',
            icon: Icons.today_outlined,
            actionLabel: 'فتح أول صفحة',
            onAction: () => _openPage(unread.first),
          ),
          AppCard(
            child: Column(
              children: [
                for (final page in today)
                  CheckboxListTile(
                    value: false,
                    onChanged: (_) => store.markPageRead(page, true),
                    controlAffinity: ListTileControlAffinity.leading,
                    contentPadding: EdgeInsets.zero,
                    title: Text('صفحة ${arabicDigits(page)}'),
                    subtitle: Text(
                      'الجزء ${arabicDigits(((page - 1) ~/ 20) + 1)}',
                    ),
                    secondary: IconButton(
                      tooltip: 'اقرأ',
                      onPressed: () => _openPage(page),
                      icon: const Icon(Icons.chevron_left),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          FilledButton.tonalIcon(
            onPressed: () => store.markPagesRead(today),
            icon: const Icon(Icons.done_all),
            label: const Text('تحديد ورد اليوم كمقروء'),
            style: FilledButton.styleFrom(
              minimumSize: const Size.fromHeight(48),
            ),
          ),
        ] else ...[
          AppCard(
            color: scheme.primaryContainer.withValues(alpha: 0.5),
            child: Column(
              children: [
                Icon(Icons.celebration_outlined,
                    size: 48, color: scheme.primary),
                const SizedBox(height: 10),
                Text(
                  'أتممت الختمة',
                  style: Theme.of(context)
                      .textTheme
                      .titleMedium
                      ?.copyWith(fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 4),
                const Text('تقبّل الله منك، وبارك في علمك وعملك.'),
              ],
            ),
          ),
        ],
        const SizedBox(height: 20),
        Text(
          'يمكنك فتح أي صفحة وقراءتها، ثم العودة لتحديدها كمقروءة.',
          textAlign: TextAlign.center,
          style: Theme.of(context)
              .textTheme
              .bodySmall
              ?.copyWith(color: scheme.onSurfaceVariant),
        ),
      ],
    );
  }
}

class _PreviewStat extends StatelessWidget {
  const _PreviewStat({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(
          value,
          style: Theme.of(context)
              .textTheme
              .titleMedium
              ?.copyWith(fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 2),
        Text(label, style: Theme.of(context).textTheme.bodySmall),
      ],
    );
  }
}
