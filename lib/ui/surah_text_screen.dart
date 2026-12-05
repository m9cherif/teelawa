import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';

import '../core/arabic.dart';
import '../data/models.dart';
import '../data/quran_repository.dart';
import '../data/user_store.dart';
import 'ai_teacher_screen.dart';
import 'ayah_actions.dart';
import 'reader_screen.dart';
import 'widgets.dart';

class SurahTextScreen extends StatefulWidget {
  const SurahTextScreen({
    super.key,
    required this.surahNumber,
    this.initialAyah,
  });

  final int surahNumber;
  final int? initialAyah;

  @override
  State<SurahTextScreen> createState() => _SurahTextScreenState();
}

class _SurahTextScreenState extends State<SurahTextScreen> {
  final Map<int, GlobalKey> _keys = {};
  bool _scrolled = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _scrollToInitial());
  }

  void _scrollToInitial() {
    if (_scrolled) return;
    final target = widget.initialAyah;
    if (target == null) return;
    final context = _keys[target]?.currentContext;
    if (context == null) {
      Future.delayed(const Duration(milliseconds: 250), () {
        if (mounted) _scrollToInitial();
      });
      return;
    }
    _scrolled = true;
    Scrollable.ensureVisible(
      context,
      duration: const Duration(milliseconds: 400),
      alignment: 0.15,
    );
  }

  void _openSurah(int number) {
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(
        builder: (_) => SurahTextScreen(surahNumber: number),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final repo = context.watch<QuranRepository>();
    final store = context.watch<UserStore>();
    final scheme = Theme.of(context).colorScheme;
    final surah = repo.surah(widget.surahNumber);
    final all = repo.ayahsOfSurah(widget.surahNumber);
    final basmala = surah.hasSeparateBasmala && all.isNotEmpty && all.first.number == 0
        ? all.first
        : null;
    final ayahs = all.where((a) => a.number > 0).toList();
    final fontSize = 26 * store.fontScale;

    return Scaffold(
      appBar: AppBar(
        title: Text('سورة ${surah.arabicName}'),
        actions: [
          IconButton(
            tooltip: 'المصحف',
            icon: const Icon(Icons.menu_book_outlined),
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => ReaderScreen(
                    initialPage: surah.startPage,
                    initialSurah: surah.number,
                    initialAyah: widget.initialAyah,
                  ),
                ),
              );
            },
          ),
          IconButton(
            tooltip: 'خيارات',
            icon: const Icon(Icons.more_horiz),
            onPressed: () async {
              final text = StringBuffer('سورة ${surah.arabicName}\n\n');
              for (final ayah in ayahs) {
                text.writeln(
                  '${ayah.text} ${arabicDigits(ayah.number)}',
                );
              }
              await showModalBottomSheet<void>(
                context: context,
                showDragHandle: true,
                builder: (sheet) => SafeArea(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        ListTile(
                          leading: const Icon(Icons.copy_all_outlined),
                          title: const Text('نسخ السورة'),
                          onTap: () {
                            Navigator.pop(sheet);
                            _copy(text.toString());
                          },
                        ),
                        ListTile(
                          leading: const Icon(Icons.share_outlined),
                          title: const Text('مشاركة السورة'),
                          onTap: () {
                            Navigator.pop(sheet);
                            _share(surah, text.toString());
                          },
                        ),
                        ListTile(
                          leading: const Icon(Icons.auto_awesome_outlined),
                          title: const Text('تفسير السورة'),
                          onTap: () {
                            Navigator.pop(sheet);
                            _tafsir(surah, ayahs);
                          },
                        ),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
        children: [
          _SurahHeader(surah: surah),
          if (basmala != null) ...[
            const SizedBox(height: 18),
            Text(
              basmala.text,
              textAlign: TextAlign.center,
              textDirection: TextDirection.rtl,
              style: TextStyle(
                fontFamily: 'Amiri',
                fontSize: fontSize + 2,
                height: 1.9,
                color: scheme.primary,
              ),
            ),
            const SizedBox(height: 10),
            Divider(color: scheme.outlineVariant.withValues(alpha: 0.4)),
          ],
          const SizedBox(height: 8),
          for (final ayah in ayahs)
            _SurahAyahTile(
              key: _keys.putIfAbsent(ayah.number, () => GlobalKey()),
              ayah: ayah,
              fontSize: fontSize,
              highlighted: ayah.number == widget.initialAyah,
              onTap: () => showAyahActions(context, ayah),
            ),
          const SizedBox(height: 12),
          Row(
            children: [
              if (widget.surahNumber > 1)
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => _openSurah(widget.surahNumber - 1),
                    icon: const Icon(Icons.chevron_right),
                    label: Text(
                      'سورة ${repo.surah(widget.surahNumber - 1).arabicName}',
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ),
              if (widget.surahNumber > 1 && widget.surahNumber < 114)
                const SizedBox(width: 12),
              if (widget.surahNumber < 114)
                Expanded(
                  child: FilledButton.icon(
                    onPressed: () => _openSurah(widget.surahNumber + 1),
                    icon: const Icon(Icons.chevron_left),
                    label: Text(
                      'سورة ${repo.surah(widget.surahNumber + 1).arabicName}',
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Future<void> _copy(String text) async {
    await Clipboard.setData(ClipboardData(text: text));
    if (mounted) showAppSnack(context, 'تم نسخ السورة');
  }

  Future<void> _share(SurahInfo surah, String text) async {
    await SharePlus.instance.share(
      ShareParams(subject: 'سورة ${surah.arabicName}', text: text),
    );
  }

  Future<void> _tafsir(SurahInfo surah, List<Ayah> ayahs) async {
    final prompt = 'أريد تفسيرًا موجزًا لسورة ${surah.arabicName} '
        '(${surah.place}، ${arabicDigits(surah.numberedAyahCount)} آية). '
        'اذكر محور السورة، وأهم موضوعاتها، وأبرز الفوائد والهدايات.';
    if (!mounted) return;
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => AiTeacherScreen(
          initialPrompt: prompt,
          title: 'تفسير سورة ${surah.arabicName}',
        ),
      ),
    );
  }
}

class _SurahHeader extends StatelessWidget {
  const _SurahHeader({required this.surah});

  final SurahInfo surah;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            scheme.primary,
            scheme.primary.withValues(alpha: 0.75),
          ],
          begin: Alignment.topRight,
          end: Alignment.bottomLeft,
        ),
        borderRadius: BorderRadius.circular(22),
      ),
      child: Column(
        children: [
          Container(
            width: 56,
            height: 56,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.15),
              shape: BoxShape.circle,
              border: Border.all(
                color: Colors.white.withValues(alpha: 0.5),
              ),
            ),
            child: Text(
              arabicDigits(surah.number),
              style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.bold,
                fontSize: 18,
              ),
            ),
          ),
          const SizedBox(height: 12),
          Text(
            'سورة ${surah.arabicName}',
            style: const TextStyle(
              color: Colors.white,
              fontSize: 26,
              fontWeight: FontWeight.bold,
              fontFamily: 'Amiri',
            ),
          ),
          const SizedBox(height: 4),
          Text(
            surah.translation,
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.85),
              fontSize: 13,
            ),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            alignment: WrapAlignment.center,
            children: [
              _HeaderPill(label: surah.place),
              _HeaderPill(
                label: '${arabicDigits(surah.numberedAyahCount)} آية',
              ),
              _HeaderPill(label: 'تبدأ ص ${arabicDigits(surah.startPage)}'),
            ],
          ),
        ],
      ),
    );
  }
}

class _HeaderPill extends StatelessWidget {
  const _HeaderPill({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.18),
        borderRadius: BorderRadius.circular(30),
      ),
      child: Text(
        label,
        style: const TextStyle(color: Colors.white, fontSize: 12),
      ),
    );
  }
}

class _SurahAyahTile extends StatelessWidget {
  const _SurahAyahTile({
    super.key,
    required this.ayah,
    required this.fontSize,
    required this.highlighted,
    required this.onTap,
  });

  final Ayah ayah;
  final double fontSize;
  final bool highlighted;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 10),
      decoration: BoxDecoration(
        color: highlighted
            ? scheme.primaryContainer.withValues(alpha: 0.45)
            : scheme.surfaceContainerHighest.withValues(alpha: 0.35),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: highlighted
              ? scheme.primary.withValues(alpha: 0.4)
              : scheme.outlineVariant.withValues(alpha: 0.3),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          GestureDetector(
            onLongPress: onTap,
            child: Text(
              ayah.text,
              textDirection: TextDirection.rtl,
              style: TextStyle(
                fontFamily: 'Amiri',
                fontSize: fontSize,
                height: 1.95,
                color: scheme.onSurface,
              ),
            ),
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              AyahNumberBadge(number: ayah.number),
              const Spacer(),
              IconButton(
                visualDensity: VisualDensity.compact,
                tooltip: 'خيارات الآية',
                onPressed: onTap,
                icon: const Icon(Icons.more_horiz, size: 20),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
