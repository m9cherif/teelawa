import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../core/constants.dart';
import '../data/user_store.dart';
import 'about_screen.dart';
import 'bookmarks_screen.dart';
import 'widgets.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  late final TextEditingController _audioBase;
  bool _audioInitialized = false;

  @override
  void initState() {
    super.initState();
    _audioBase = TextEditingController();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_audioInitialized) {
      _audioBase.text = context.read<UserStore>().audioBase;
      _audioInitialized = true;
    }
  }

  @override
  void dispose() {
    _audioBase.dispose();
    super.dispose();
  }

  Future<void> _saveAudioBase() async {
    final value = _audioBase.text.trim();
    if (value.isNotEmpty &&
        !value.startsWith('http://') &&
        !value.startsWith('https://')) {
      showAppSnack(context, 'أدخل رابطًا يبدأ بـ http أو https');
      return;
    }
    await context.read<UserStore>().setAudioBase(value);
    if (mounted) showAppSnack(context, 'تم حفظ مصدر الصوت');
  }

  Future<void> _clearBookmarks(UserStore store) async {
    final confirmed = await _confirm(
      'حذف كل المحفوظات؟',
      'سيتم حذف جميع الآيات المحفوظة.',
    );
    if (!confirmed) return;
    for (final bookmark in List.of(store.bookmarks)) {
      await store.removeBookmark(bookmark.key);
    }
    if (mounted) showAppSnack(context, 'تم حذف المحفوظات');
  }

  Future<void> _reset(UserStore store) async {
    final confirmed = await _confirm(
      'إعادة ضبط التطبيق؟',
      'ستُحذف المحفوظات وخطة الختمة وتعود الإعدادات للوضع الافتراضي.',
    );
    if (!confirmed) return;
    for (final bookmark in List.of(store.bookmarks)) {
      await store.removeBookmark(bookmark.key);
    }
    await store.clearKhatma();
    await store.setThemeStyle(AppThemeStyle.system);
    await store.setFontScale(1);
    await store.setAutoScroll(true);
    await store.setAudioBase('');
    if (!mounted) return;
    _audioBase.clear();
    showAppSnack(context, 'تمت إعادة الضبط');
  }

  Future<bool> _confirm(String title, String message) async {
    final result = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: Text(title),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog, false),
            child: const Text('إلغاء'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialog, true),
            child: const Text('تأكيد'),
          ),
        ],
      ),
    );
    return result == true;
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<UserStore>();
    final scheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(title: const Text('الإعدادات')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 28),
        children: [
          const SectionHeader(
            title: 'المظهر',
            icon: Icons.palette_outlined,
          ),
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'نمط العرض',
                  style: Theme.of(context).textTheme.labelLarge,
                ),
                const SizedBox(height: 10),
                SegmentedButton<AppThemeStyle>(
                  showSelectedIcon: false,
                  segments: const [
                    ButtonSegment(
                      value: AppThemeStyle.system,
                      label: Text('النظام'),
                      icon: Icon(Icons.brightness_auto_outlined),
                    ),
                    ButtonSegment(
                      value: AppThemeStyle.light,
                      label: Text('فاتح'),
                      icon: Icon(Icons.light_mode_outlined),
                    ),
                    ButtonSegment(
                      value: AppThemeStyle.dark,
                      label: Text('داكن'),
                      icon: Icon(Icons.dark_mode_outlined),
                    ),
                    ButtonSegment(
                      value: AppThemeStyle.sepia,
                      label: Text('ورقي'),
                      icon: Icon(Icons.menu_book_outlined),
                    ),
                  ],
                  selected: {store.themeStyle},
                  onSelectionChanged: (values) =>
                      store.setThemeStyle(values.first),
                ),
                const SizedBox(height: 22),
                Row(
                  children: [
                    Text(
                      'حجم خط المصحف',
                      style: Theme.of(context).textTheme.labelLarge,
                    ),
                    const Spacer(),
                    Text(
                      '${(store.fontScale * 100).round()}%',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                ),
                Slider(
                  value: store.fontScale,
                  min: 0.8,
                  max: 1.8,
                  divisions: 10,
                  label: '${(store.fontScale * 100).round()}%',
                  onChanged: (value) => store.setFontScale(value),
                ),
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: scheme.surfaceContainerHighest
                        .withValues(alpha: 0.5),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Text(
                    'بِسْمِ اللَّهِ الرَّحْمَٰنِ الرَّحِيمِ',
                    textAlign: TextAlign.center,
                    textDirection: TextDirection.rtl,
                    style: TextStyle(
                      fontFamily: 'Amiri',
                      fontSize: 22 * store.fontScale,
                      height: 1.7,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          const SectionHeader(
            title: 'القراءة والتلاوة',
            icon: Icons.headphones_outlined,
          ),
          AppCard(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                SwitchListTile(
                  value: store.autoScroll,
                  onChanged: store.setAutoScroll,
                  secondary: const Icon(Icons.vertical_align_center),
                  title: const Text('تمرير تلقائي'),
                  subtitle:
                      const Text('تتبّع الكلمة أثناء تشغيل التلاوة'),
                ),
                const Divider(height: 1),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        'مصدر ملفات الصوت',
                        style: Theme.of(context).textTheme.labelLarge,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'اتركه فارغًا لاستخدام المصدر الافتراضي. '
                        'يمكنك وضع رابط مجلد يحتوي على 001.mp3 …',
                        style: Theme.of(context)
                            .textTheme
                            .bodySmall
                            ?.copyWith(color: scheme.onSurfaceVariant),
                      ),
                      const SizedBox(height: 10),
                      TextField(
                        controller: _audioBase,
                        keyboardType: TextInputType.url,
                        textDirection: TextDirection.ltr,
                        decoration: InputDecoration(
                          hintText: AppConstants.quranCdn,
                          prefixIcon: const Icon(Icons.link),
                        ),
                      ),
                      const SizedBox(height: 8),
                      Align(
                        alignment: AlignmentDirectional.centerEnd,
                        child: FilledButton.tonalIcon(
                          onPressed: _saveAudioBase,
                          icon: const Icon(Icons.save_outlined),
                          label: const Text('حفظ'),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          const SectionHeader(
            title: 'البيانات',
            icon: Icons.storage_outlined,
          ),
          AppCard(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.bookmark_border),
                  title: const Text('المحفوظات'),
                  subtitle: Text('${store.bookmarkCount} آية محفوظة'),
                  trailing: const Icon(Icons.chevron_left),
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => const BookmarksScreen(),
                    ),
                  ),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: Icon(Icons.delete_sweep_outlined,
                      color: scheme.error),
                  title: Text(
                    'حذف كل المحفوظات',
                    style: TextStyle(color: scheme.error),
                  ),
                  onTap: store.bookmarks.isEmpty
                      ? null
                      : () => _clearBookmarks(store),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: Icon(Icons.restart_alt, color: scheme.error),
                  title: Text(
                    'إعادة الضبط',
                    style: TextStyle(color: scheme.error),
                  ),
                  onTap: () => _reset(store),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          const SectionHeader(
            title: 'حول',
            icon: Icons.info_outline,
          ),
          AppCard(
            padding: EdgeInsets.zero,
            child: ListTile(
              leading: const Icon(Icons.menu_book_outlined),
              title: const Text('عن تطبيق تلاوة'),
              subtitle: const Text('الإصدار 1.0.0'),
              trailing: const Icon(Icons.chevron_left),
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const AboutScreen()),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
