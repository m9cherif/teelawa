import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../core/arabic.dart';
import '../data/models.dart';
import '../data/quran_repository.dart';
import 'reader_screen.dart';
import 'surah_text_screen.dart';
import 'widgets.dart';

enum _SurahFilter { all, meccan, medinan }

class SurahListScreen extends StatefulWidget {
  const SurahListScreen({super.key});

  @override
  State<SurahListScreen> createState() => _SurahListScreenState();
}

class _SurahListScreenState extends State<SurahListScreen> {
  final TextEditingController _search = TextEditingController();
  _SurahFilter _filter = _SurahFilter.all;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  List<SurahInfo> _filtered(QuranRepository repo) {
    final query = normalizeArabic(_search.text.trim());
    return repo.surahs.where((surah) {
      final matchesFilter = switch (_filter) {
        _SurahFilter.all => true,
        _SurahFilter.meccan => surah.isMeccan,
        _SurahFilter.medinan => !surah.isMeccan,
      };
      if (!matchesFilter) return false;
      if (query.isEmpty) return true;
      return normalizeArabic(surah.arabicName).contains(query) ||
          surah.englishName.toLowerCase().contains(query) ||
          surah.translation.contains(_search.text.trim()) ||
          surah.number.toString() == query;
    }).toList();
  }

  void _open(SurahInfo surah, {bool textMode = false}) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => textMode
            ? SurahTextScreen(surahNumber: surah.number)
            : ReaderScreen(
                initialPage: surah.startPage,
                initialSurah: surah.number,
              ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final repo = context.watch<QuranRepository>();
    final filtered = _filtered(repo);
    final scheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text('السور'),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: Center(
              child: Text(
                '${arabicDigits(filtered.length)} سورة',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ),
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
            child: TextField(
              controller: _search,
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(
                hintText: 'ابحث باسم السورة أو رقمها…',
                prefixIcon: const Icon(Icons.search_rounded),
                suffixIcon: _search.text.isEmpty
                    ? null
                    : IconButton(
                        tooltip: 'مسح',
                        icon: const Icon(Icons.close),
                        onPressed: () {
                          _search.clear();
                          setState(() {});
                        },
                      ),
              ),
            ),
          ),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              children: [
                ChoiceChip(
                  label: const Text('الكل'),
                  selected: _filter == _SurahFilter.all,
                  onSelected: (_) =>
                      setState(() => _filter = _SurahFilter.all),
                ),
                const SizedBox(width: 8),
                ChoiceChip(
                  label: const Text('مكية'),
                  selected: _filter == _SurahFilter.meccan,
                  onSelected: (_) =>
                      setState(() => _filter = _SurahFilter.meccan),
                ),
                const SizedBox(width: 8),
                ChoiceChip(
                  label: const Text('مدنية'),
                  selected: _filter == _SurahFilter.medinan,
                  onSelected: (_) =>
                      setState(() => _filter = _SurahFilter.medinan),
                ),
              ],
            ),
          ),
          const SizedBox(height: 4),
          Expanded(
            child: filtered.isEmpty
                ? const EmptyState(
                    icon: Icons.search_off_rounded,
                    title: 'لا توجد نتائج',
                    subtitle: 'جرّب اسمًا آخر أو رقم السورة.',
                  )
                : ListView.separated(
                    padding: const EdgeInsets.fromLTRB(12, 4, 12, 24),
                    itemCount: filtered.length,
                    separatorBuilder: (_, _) => Divider(
                      height: 1,
                      color: scheme.outlineVariant.withValues(alpha: 0.25),
                    ),
                    itemBuilder: (context, index) {
                      final surah = filtered[index];
                      return SurahTile(
                        surah: surah,
                        onTap: () => _open(surah),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              'ص ${arabicDigits(surah.startPage)}',
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                            IconButton(
                              tooltip: 'قراءة نصية',
                              onPressed: () => _open(surah, textMode: true),
                              icon: const Icon(Icons.text_snippet_outlined),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}
