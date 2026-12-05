import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../core/arabic.dart';
import '../data/quran_repository.dart';
import '../data/user_store.dart';
import 'reader_screen.dart';
import 'recite_screen.dart';
import 'widgets.dart';

class PracticeScreen extends StatefulWidget {
  const PracticeScreen({super.key});

  @override
  State<PracticeScreen> createState() => _PracticeScreenState();
}

class _PracticeScreenState extends State<PracticeScreen> {
  int? _surah;
  int _ayah = 1;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _surah ??= context.read<UserStore>().lastRead?.surah ?? 1;
  }

  void _selectSurah(int value) {
    setState(() {
      _surah = value;
      _ayah = 1;
    });
  }

  void _start() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ReciteScreen(surah: _surah ?? 1, ayah: _ayah),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final repo = context.watch<QuranRepository>();
    final scheme = Theme.of(context).colorScheme;
    final surahNumber = _surah ?? 1;
    final info = repo.surah(surahNumber);
    final maxAyah = info.numberedAyahCount;
    final ayah = _ayah.clamp(1, maxAyah);
    final current = repo.ayah(surahNumber, ayah);

    return Scaffold(
      appBar: AppBar(title: const Text('تدريب التلاوة')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
        children: [
          AppCard(
            color: scheme.primaryContainer.withValues(alpha: 0.45),
            child: Row(
              children: [
                Icon(Icons.graphic_eq_rounded, color: scheme.primary, size: 32),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    'اختر الآية، ثم سجّل تلاوتك ليتم تحليلها ومقارنتها بالنص.',
                    style: Theme.of(context)
                        .textTheme
                        .bodySmall
                        ?.copyWith(height: 1.6),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                DropdownButtonFormField<int>(
                  initialValue: surahNumber,
                  decoration: const InputDecoration(labelText: 'السورة'),
                  items: [
                    for (final s in repo.surahs)
                      DropdownMenuItem(
                        value: s.number,
                        child: Text('${s.number}. ${s.arabicName}'),
                      ),
                  ],
                  onChanged: (value) {
                    if (value != null) _selectSurah(value);
                  },
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<int>(
                  initialValue: ayah,
                  decoration: const InputDecoration(labelText: 'الآية'),
                  items: [
                    for (var i = 1; i <= maxAyah; i++)
                      DropdownMenuItem(
                        value: i,
                        child: Text('الآية ${arabicDigits(i)}'),
                      ),
                  ],
                  onChanged: (value) {
                    if (value != null) setState(() => _ayah = value);
                  },
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          if (current != null)
            AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      InfoPill(
                        icon: Icons.menu_book_outlined,
                        label: info.arabicName,
                      ),
                      const SizedBox(width: 6),
                      InfoPill(
                        icon: Icons.format_list_numbered,
                        label: 'الآية ${arabicDigits(current.number)}',
                      ),
                      const Spacer(),
                      IconButton(
                        tooltip: 'افتح في المصحف',
                        onPressed: () => Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => ReaderScreen(
                              initialPage: current.page,
                              initialSurah: surahNumber,
                              initialAyah: current.number,
                            ),
                          ),
                        ),
                        icon: const Icon(Icons.open_in_new),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Text(
                    current.text,
                    textAlign: TextAlign.center,
                    textDirection: TextDirection.rtl,
                    style: const TextStyle(
                      fontFamily: 'Amiri',
                      fontSize: 24,
                      height: 2,
                    ),
                  ),
                ],
              ),
            ),
          const SizedBox(height: 18),
          FilledButton.icon(
            onPressed: _start,
            icon: const Icon(Icons.mic_none_rounded),
            label: const Text('ابدأ التسجيل'),
            style: FilledButton.styleFrom(
              minimumSize: const Size.fromHeight(54),
            ),
          ),
        ],
      ),
    );
  }
}
