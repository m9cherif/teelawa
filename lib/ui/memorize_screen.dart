import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../core/arabic.dart';
import '../data/models.dart';
import '../data/quran_repository.dart';
import 'reader_screen.dart';
import 'recite_screen.dart';
import 'widgets.dart';

enum _MemorizeLevel { none, random, all }

class MemorizeScreen extends StatefulWidget {
  const MemorizeScreen({
    super.key,
    required this.surah,
    required this.startAyah,
  });

  final int surah;
  final int startAyah;

  @override
  State<MemorizeScreen> createState() => _MemorizeScreenState();
}

class _MemorizeScreenState extends State<MemorizeScreen> {
  late int _ayah;
  late int _lastAyah;
  final Set<int> _revealed = {};
  _MemorizeLevel _level = _MemorizeLevel.random;

  @override
  void initState() {
    super.initState();
    final repo = context.read<QuranRepository>();
    final numbered = repo
        .ayahsOfSurah(widget.surah)
        .where((a) => a.number > 0)
        .toList();
    _lastAyah = numbered.isEmpty ? 1 : numbered.last.number;
    _ayah = widget.startAyah.clamp(1, _lastAyah);
  }

  Ayah? _currentAyah(QuranRepository repo) =>
      repo.ayah(widget.surah, _ayah);

  Set<int> _hiddenWords(Ayah ayah) {
    final hidden = <int>{};
    for (var i = 0; i < ayah.words.length; i++) {
      final word = ayah.words[i];
      final hide = switch (_level) {
        _MemorizeLevel.none => false,
        _MemorizeLevel.all => true,
        _MemorizeLevel.random => (i + ayah.number) % 3 == 0,
      };
      if (hide && !_revealed.contains(word.id)) hidden.add(word.id);
    }
    return hidden;
  }

  void _revealAll(Ayah ayah) {
    setState(() {
      for (final word in ayah.words) {
        _revealed.add(word.id);
      }
    });
  }

  void _next() {
    if (_ayah >= _lastAyah) {
      showAppSnack(context, 'أتممت الآيات المتاحة في هذه السورة.');
      return;
    }
    setState(() => _ayah++);
  }

  void _previous() {
    if (_ayah <= 1) return;
    setState(() => _ayah--);
  }

  @override
  Widget build(BuildContext context) {
    final repo = context.watch<QuranRepository>();
    final surah = repo.surah(widget.surah);
    final ayah = _currentAyah(repo);
    final scheme = Theme.of(context).colorScheme;
    if (ayah == null) {
      return Scaffold(
        appBar: AppBar(title: Text('تحفيظ سورة ${surah.arabicName}')),
        body: const EmptyState(
          icon: Icons.menu_book_outlined,
          title: 'لا توجد آيات للتحفيظ',
        ),
      );
    }
    final hidden = _hiddenWords(ayah);
    final totalWords = ayah.words.length;
    final revealedCount = totalWords - hidden.length;
    final progress = totalWords == 0 ? 0.0 : revealedCount / totalWords;

    return Scaffold(
      appBar: AppBar(
        title: Text('تحفيظ سورة ${surah.arabicName}'),
        actions: [
          IconButton(
            tooltip: 'استماع',
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => ReaderScreen(
                    initialPage: ayah.page,
                    initialSurah: ayah.surah,
                    initialAyah: ayah.number,
                    autoplay: true,
                  ),
                ),
              );
            },
            icon: const Icon(Icons.headphones_outlined),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(18, 14, 18, 28),
        children: [
          Row(
            children: [
              InfoPill(
                label: 'الآية ${arabicDigits(_ayah)}',
                icon: Icons.bookmark_border,
              ),
              const SizedBox(width: 8),
              InfoPill(
                label: '${arabicDigits(_lastAyah)} آية',
                icon: Icons.format_list_numbered,
              ),
            ],
          ),
          const SizedBox(height: 14),
          SegmentedButton<_MemorizeLevel>(
            showSelectedIcon: false,
            segments: const [
              ButtonSegment(
                value: _MemorizeLevel.none,
                label: Text('كاملة'),
              ),
              ButtonSegment(
                value: _MemorizeLevel.random,
                label: Text('متفرقة'),
              ),
              ButtonSegment(
                value: _MemorizeLevel.all,
                label: Text('مخفية'),
              ),
            ],
            selected: {_level},
            onSelectionChanged: (value) {
              setState(() {
                _level = value.first;
                if (_level == _MemorizeLevel.none) {
                  for (final word in ayah.words) {
                    _revealed.add(word.id);
                  }
                }
              });
            },
          ),
          const SizedBox(height: 14),
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Text(
                      'التقدم',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                    const Spacer(),
                    Text(
                      '${arabicDigits(revealedCount)} / ${arabicDigits(totalWords)}',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: LinearProgressIndicator(
                    value: progress,
                    minHeight: 8,
                    backgroundColor:
                        scheme.outlineVariant.withValues(alpha: 0.3),
                  ),
                ),
                const SizedBox(height: 18),
                Wrap(
                  alignment: WrapAlignment.center,
                  spacing: 2,
                  runSpacing: 6,
                  textDirection: TextDirection.rtl,
                  children: [
                    for (var i = 0; i < ayah.words.length; i++)
                      _MemorizeWord(
                        word: ayah.words[i],
                        hidden: hidden.contains(ayah.words[i].id),
                        onTap: () {
                          setState(() {
                            _revealed.add(ayah.words[i].id);
                          });
                        },
                      ),
                  ],
                ),
                if (hidden.isNotEmpty) ...[
                  const SizedBox(height: 14),
                  Text(
                    'اضغط على المربّع لكشف الكلمة، وحاول تذكّرها أولًا.',
                    textAlign: TextAlign.center,
                    style: Theme.of(context)
                        .textTheme
                        .bodySmall
                        ?.copyWith(color: scheme.onSurfaceVariant),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _ayah > 1 ? _previous : null,
                  icon: const Icon(Icons.chevron_right),
                  label: const Text('السابقة'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: FilledButton.tonalIcon(
                  onPressed: () => _revealAll(ayah),
                  icon: const Icon(Icons.visibility_outlined),
                  label: const Text('كشف'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _ayah < _lastAyah ? _next : null,
                  icon: const Icon(Icons.chevron_left),
                  label: const Text('التالية'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 22),
          FilledButton.icon(
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => ReciteScreen(
                    surah: widget.surah,
                    ayah: _ayah,
                  ),
                ),
              );
            },
            icon: const Icon(Icons.mic_none_rounded),
            label: const Text('اختبر حفظك بصوتك'),
            style: FilledButton.styleFrom(
              minimumSize: const Size.fromHeight(52),
            ),
          ),
          const SizedBox(height: 12),
          Text(
            'خطة مقترحة: اقرأ الآية ثلاث مرات، ثم أخفِ الكلمات المتفرقة، '
            'ثم أخفِ الآية كاملة، وأخيرًا اختبر نفسك بالتسجيل.',
            textAlign: TextAlign.center,
            style: Theme.of(context)
                .textTheme
                .bodySmall
                ?.copyWith(color: scheme.onSurfaceVariant),
          ),
        ],
      ),
    );
  }
}

class _MemorizeWord extends StatelessWidget {
  const _MemorizeWord({
    required this.word,
    required this.hidden,
    required this.onTap,
  });

  final QuranWord word;
  final bool hidden;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    const fontSize = 27.0;
    if (!hidden) {
      return Text(
        word.text,
        textDirection: TextDirection.rtl,
        style: const TextStyle(
          fontFamily: 'Amiri',
          fontSize: fontSize,
          height: 1.9,
        ),
      );
    }
    final width = math.max(
      26.0,
      math.min(120.0, word.text.runes.length * fontSize * 0.5),
    );
    return InkWell(
      borderRadius: BorderRadius.circular(8),
      onTap: onTap,
      child: Container(
        width: width,
        height: fontSize * 1.25,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: scheme.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: scheme.outlineVariant.withValues(alpha: 0.5),
          ),
        ),
        child: Text(
          '؟',
          style: TextStyle(
            fontSize: fontSize * 0.7,
            color: scheme.onSurfaceVariant,
          ),
        ),
      ),
    );
  }
}
