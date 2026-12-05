import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../core/arabic.dart';
import '../data/models.dart';
import '../data/quran_repository.dart';
import '../data/user_store.dart';
import 'ai_teacher_screen.dart';
import 'bookmarks_screen.dart';
import 'khatma_screen.dart';
import 'memorize_screen.dart';
import 'ocr_screen.dart';
import 'reader_screen.dart';
import 'recite_screen.dart';
import 'search_screen.dart';
import 'settings_screen.dart';
import 'surah_list_screen.dart';
import 'widgets.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  static const _featured = [18, 36, 55, 67, 56, 1, 112, 113, 114];

  String _greeting() {
    final hour = DateTime.now().hour;
    if (hour < 12) return 'صباح الخير';
    if (hour < 17) return 'مساء الخير';
    return 'طاب مساؤك';
  }

  Ayah _dailyAyah(QuranRepository repo) {
    if (repo.words.isEmpty) {
      throw StateError('Quran data is not loaded');
    }
    final days = DateTime.now().difference(DateTime(2024, 1, 1)).inDays;
    final start = (days * 131) % repo.words.length;
    for (var offset = 0; offset < 40; offset++) {
      final word = repo.words[(start + offset) % repo.words.length];
      final ayah = repo.ayah(word.surah, word.ayah);
      if (ayah != null && ayah.number > 0) return ayah;
    }
    return repo.ayah(1, 1)!;
  }

  void _openReader(
    BuildContext context, {
    int page = 1,
    int? surah,
    int? ayah,
    bool autoplay = false,
  }) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ReaderScreen(
          initialPage: page,
          initialSurah: surah,
          initialAyah: ayah,
          autoplay: autoplay,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final repo = context.watch<QuranRepository>();
    final store = context.watch<UserStore>();
    final scheme = Theme.of(context).colorScheme;
    final last = store.lastRead;
    final daily = _dailyAyah(repo);
    final dailySurah = repo.surah(daily.surah);
    final khatma = store.khatma;

    return Scaffold(
      appBar: AppBar(
        title: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              _greeting(),
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const Text('تلاوة'),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'الإعدادات',
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const SettingsScreen()),
            ),
            icon: const Icon(Icons.settings_outlined),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(18, 8, 18, 28),
        children: [
          if (last != null)
            GradientBanner(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.auto_stories,
                          color: Colors.white70, size: 18),
                      const SizedBox(width: 8),
                      Text(
                        'متابعة القراءة',
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.85),
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'سورة ${repo.surah(last.surah).arabicName}',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 26,
                      fontFamily: 'Amiri',
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'الآية ${arabicDigits(last.ayah)} · الصفحة ${arabicDigits(last.page)}',
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.85),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      FilledButton.icon(
                        onPressed: () => _openReader(
                          context,
                          page: last.page,
                          surah: last.surah,
                          ayah: last.ayah,
                        ),
                        style: FilledButton.styleFrom(
                          backgroundColor: Colors.white,
                          foregroundColor: scheme.primary,
                        ),
                        icon: const Icon(Icons.play_arrow_rounded),
                        label: const Text('أكمل'),
                      ),
                      const SizedBox(width: 10),
                      OutlinedButton.icon(
                        onPressed: () => _openReader(
                          context,
                          page: last.page,
                          surah: last.surah,
                          ayah: last.ayah,
                          autoplay: true,
                        ),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: Colors.white,
                          side: BorderSide(
                            color: Colors.white.withValues(alpha: 0.6),
                          ),
                        ),
                        icon: const Icon(Icons.headphones_outlined),
                        label: const Text('استمع'),
                      ),
                    ],
                  ),
                ],
              ),
            )
          else
            GradientBanner(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text(
                    'ابدأ رحلتك مع القرآن',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 24,
                      fontWeight: FontWeight.bold,
                      fontFamily: 'Amiri',
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'مصحف كامل، تلاوة متزامنة، تحفيظ، وتدبر بمساعدة الذكاء الاصطناعي.',
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.85),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Align(
                    alignment: Alignment.centerRight,
                    child: FilledButton.icon(
                      onPressed: () => _openReader(context),
                      style: FilledButton.styleFrom(
                        backgroundColor: Colors.white,
                        foregroundColor: scheme.primary,
                      ),
                      icon: const Icon(Icons.menu_book_outlined),
                      label: const Text('افتح المصحف'),
                    ),
                  ),
                ],
              ),
            ),
          const SizedBox(height: 20),
          SectionHeader(
            title: 'آية اليوم',
            icon: Icons.wb_sunny_outlined,
            actionLabel: 'استماع',
            onAction: () => _openReader(
              context,
              page: daily.page,
              surah: daily.surah,
              ayah: daily.number,
              autoplay: true,
            ),
          ),
          AppCard(
            onTap: () => _openReader(
              context,
              page: daily.page,
              surah: daily.surah,
              ayah: daily.number,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  daily.text,
                  textDirection: TextDirection.rtl,
                  style: const TextStyle(
                    fontFamily: 'Amiri',
                    fontSize: 23,
                    height: 1.9,
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    InfoPill(
                      icon: Icons.menu_book_outlined,
                      label: dailySurah.arabicName,
                    ),
                    const SizedBox(width: 8),
                    InfoPill(
                      icon: Icons.format_list_numbered,
                      label: 'الآية ${arabicDigits(daily.number)}',
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          const SectionHeader(title: 'وصول سريع', icon: Icons.bolt_outlined),
          GridView.count(
            crossAxisCount: 4,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 10,
            crossAxisSpacing: 10,
            childAspectRatio: 0.86,
            children: [
              _QuickAction(
                icon: Icons.menu_book_outlined,
                label: 'المصحف',
                onTap: () => _openReader(context, page: last?.page ?? 1),
              ),
              _QuickAction(
                icon: Icons.list_alt_rounded,
                label: 'السور',
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const SurahListScreen()),
                ),
              ),
              _QuickAction(
                icon: Icons.search_rounded,
                label: 'البحث',
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const SearchScreen()),
                ),
              ),
              _QuickAction(
                icon: Icons.mic_none_rounded,
                label: 'تلاوة',
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => ReciteScreen(
                      surah: last?.surah ?? 1,
                      ayah: last?.ayah ?? 1,
                    ),
                  ),
                ),
              ),
              _QuickAction(
                icon: Icons.psychology_alt_outlined,
                label: 'تحفيظ',
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => MemorizeScreen(
                      surah: last?.surah ?? 78,
                      startAyah: last?.ayah ?? 1,
                    ),
                  ),
                ),
              ),
              _QuickAction(
                icon: Icons.event_available_outlined,
                label: 'الختمة',
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const KhatmaScreen()),
                ),
              ),
              _QuickAction(
                icon: Icons.bookmarks_outlined,
                label: 'المحفوظات',
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const BookmarksScreen()),
                ),
              ),
              _QuickAction(
                icon: Icons.document_scanner_outlined,
                label: 'مسح',
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const OcrScreen()),
                ),
              ),
              _QuickAction(
                icon: Icons.auto_awesome_outlined,
                label: 'المعلم',
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const AiTeacherScreen()),
                ),
              ),
              _QuickAction(
                icon: Icons.settings_outlined,
                label: 'الإعدادات',
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const SettingsScreen()),
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          Row(
            children: [
              Expanded(
                child: _StatCard(
                  icon: Icons.bookmark_border,
                  label: 'المحفوظات',
                  value: arabicDigits(store.bookmarkCount),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _StatCard(
                  icon: Icons.event_available_outlined,
                  label: 'الختمة',
                  value: khatma == null
                      ? '—'
                      : '${(khatma.progress * 100).round()}%',
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          SectionHeader(
            title: 'سور مختارة',
            icon: Icons.star_border_rounded,
            actionLabel: 'كل السور',
            onAction: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const SurahListScreen()),
            ),
          ),
          SizedBox(
            height: 116,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: _featured.length,
              separatorBuilder: (_, _) => const SizedBox(width: 10),
              itemBuilder: (context, index) {
                final surah = repo.surah(_featured[index]);
                return _FeaturedSurah(
                  surah: surah,
                  onTap: () => _openReader(
                    context,
                    page: surah.startPage,
                    surah: surah.number,
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: 20),
          const SectionHeader(
            title: 'الأجزاء',
            icon: Icons.grid_view_rounded,
          ),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (var juz = 1; juz <= 30; juz++)
                ActionChip(
                  label: Text('جزء ${arabicDigits(juz)}'),
                  onPressed: () =>
                      _openReader(context, page: ((juz - 1) * 20) + 1),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _QuickAction extends StatelessWidget {
  const _QuickAction({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Material(
      color: scheme.surfaceContainerHigh.withValues(alpha: 0.55),
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: Padding(
          padding: const EdgeInsets.all(8),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, color: scheme.primary, size: 26),
              const SizedBox(height: 8),
              Text(
                label,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _StatCard extends StatelessWidget {
  const _StatCard({
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return AppCard(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      child: Row(
        children: [
          Icon(icon, color: scheme.primary),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  value,
                  style: Theme.of(context)
                      .textTheme
                      .titleMedium
                      ?.copyWith(fontWeight: FontWeight.bold),
                ),
                Text(
                  label,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _FeaturedSurah extends StatelessWidget {
  const _FeaturedSurah({required this.surah, required this.onTap});

  final SurahInfo surah;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Material(
      color: scheme.primaryContainer.withValues(alpha: 0.55),
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: Container(
          width: 130,
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: scheme.primary.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  arabicDigits(surah.number),
                  style: TextStyle(
                    color: scheme.primary,
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              Text(
                surah.arabicName,
                style: const TextStyle(
                  fontFamily: 'Amiri',
                  fontSize: 22,
                  fontWeight: FontWeight.bold,
                ),
              ),
              Text(
                '${arabicDigits(surah.numberedAyahCount)} آية · ${surah.place}',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
