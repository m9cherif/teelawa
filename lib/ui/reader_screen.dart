import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';

import '../core/arabic.dart';
import '../core/constants.dart';
import '../data/models.dart';
import '../data/quran_repository.dart';
import '../data/user_store.dart';
import '../services/audio_player_service.dart';
import 'ayah_actions.dart';
import 'surah_text_screen.dart';
import 'widgets.dart';

class ReaderScreen extends StatefulWidget {
  const ReaderScreen({
    super.key,
    required this.initialPage,
    this.initialSurah,
    this.initialAyah,
    this.autoplay = false,
    this.startInTextMode = false,
  });

  final int initialPage;
  final int? initialSurah;
  final int? initialAyah;
  final bool autoplay;
  final bool startInTextMode;

  @override
  State<ReaderScreen> createState() => _ReaderScreenState();
}

class _ReaderScreenState extends State<ReaderScreen> {
  late final PageController _pageController;
  late int _page;
  late bool _textMode;
  final RecitationController _audio = RecitationController();
  final Map<String, GlobalKey> _ayahKeys = {};

  PageTimeline? _timeline;
  bool _timelineLoading = false;
  int? _lastWordId;

  @override
  void initState() {
    super.initState();
    _page = widget.initialPage.clamp(1, AppConstants.totalPages);
    _textMode = widget.startInTextMode;
    _pageController = PageController(initialPage: _page - 1);
    _audio.addListener(_onAudioChanged);
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      await _loadTimeline();
      _recordLastRead();
      if (widget.autoplay) await _play();
    });
  }

  @override
  void dispose() {
    _audio.removeListener(_onAudioChanged);
    _audio.dispose();
    _pageController.dispose();
    super.dispose();
  }

  void _onAudioChanged() {
    if (!mounted) return;
    final id = _audio.currentWordId;
    if (id != null && id != _lastWordId) {
      _lastWordId = id;
      if (_textMode && context.read<UserStore>().autoScroll) {
        final word = context.read<QuranRepository>().wordById(id);
        if (word != null) {
          final key = _ayahKeys['${word.surah}:${word.ayah}'];
          final target = key?.currentContext;
          if (target != null) {
            Scrollable.ensureVisible(
              target,
              duration: const Duration(milliseconds: 350),
              alignment: 0.3,
            );
          }
        }
      }
    }
    setState(() {});
  }

  Future<void> _loadTimeline() async {
    final repo = context.read<QuranRepository>();
    if (!repo.manifest.hasTimeline(_page)) {
      if (mounted) setState(() => _timeline = null);
      return;
    }
    setState(() => _timelineLoading = true);
    final timeline = await repo.timelineFor(_page);
    if (!mounted) return;
    setState(() {
      _timeline = timeline;
      _timelineLoading = false;
    });
  }

  void _recordLastRead() {
    final repo = context.read<QuranRepository>();
    final store = context.read<UserStore>();
    final ayahs = repo.ayahsOfPage(_page);
    if (ayahs.isEmpty) return;
    final first = ayahs.first;
    store.setLastRead(first.surah, first.number, _page);
  }

  bool get _canPlay {
    final store = context.read<UserStore>();
    final repo = context.read<QuranRepository>();
    return repo.manifest.hasAudio(_page) || store.audioBase.isNotEmpty;
  }

  Future<void> _play() async {
    if (!_canPlay) {
      showAppSnack(context, 'التلاوة غير متوفرة لهذه الصفحة.');
      return;
    }
    final store = context.read<UserStore>();
    if (_timeline == null) await _loadTimeline();
    if (!mounted) return;
    final url = AppConstants.pageAudioUrl(_page, base: store.audioBase);
    await _audio.loadPage(
      page: _page,
      url: url,
      timeline: _timeline,
      autoplay: true,
    );
  }

  Future<void> _onWordTap(QuranWord word) async {
    if (!_canPlay) {
      showAppSnack(context, 'التلاوة غير متوفرة لهذه الصفحة.');
      return;
    }
    if (_audio.page != _page) {
      await _play();
      if (!mounted) return;
    }
    await _audio.seekToWord(word.id);
  }

  Ayah? _currentAyah(QuranRepository repo) {
    final wordId = _audio.currentWordId;
    if (wordId != null) {
      final word = repo.wordById(wordId);
      if (word != null) return repo.ayah(word.surah, word.ayah);
    }
    final ayahs = repo.ayahsOfPage(_page);
    return ayahs.isEmpty ? null : ayahs.first;
  }

  Future<void> _bookmarkCurrent() async {
    final repo = context.read<QuranRepository>();
    final store = context.read<UserStore>();
    final ayah = _currentAyah(repo);
    if (ayah == null) return;
    final added = await store.toggleBookmark(
      surah: ayah.surah,
      ayah: ayah.number,
      page: ayah.page,
    );
    if (!mounted) return;
    showAppSnack(
      context,
      added ? 'تم حفظ الآية' : 'تمت إزالة الآية من المحفوظات',
    );
  }

  void _onPageChanged(int page) {
    setState(() {
      _page = page;
      _timeline = null;
      _ayahKeys.clear();
      _lastWordId = null;
    });
    _audio.clear();
    _loadTimeline();
    _recordLastRead();
  }

  void _goToPage(int page) {
    final target = page.clamp(1, AppConstants.totalPages);
    if (_textMode) {
      _onPageChanged(target);
    } else {
      _pageController.jumpToPage(target - 1);
    }
  }

  Future<void> _openJump() async {
    final repo = context.read<QuranRepository>();
    final page = await showModalBottomSheet<int>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => _JumpSheet(repo: repo, currentPage: _page),
    );
    if (page != null && mounted) _goToPage(page);
  }

  Future<void> _onMenu(String value) async {
    final repo = context.read<QuranRepository>();
    final store = context.read<UserStore>();
    switch (value) {
      case 'jump':
        await _openJump();
        break;
      case 'share':
        final ayahs = repo.ayahsOfPage(_page);
        final text = StringBuffer('صفحة ${arabicDigits(_page)} من المصحف\n\n');
        for (final ayah in ayahs.take(4)) {
          text.writeln(ayah.text);
        }
        await _shareText(text.toString());
        break;
      case 'khatma':
        if (store.khatma == null) {
          showAppSnack(context, 'أنشئ خطة ختمة أولًا من صفحة الختمة.');
        } else {
          await store.markPageRead(_page, true);
          if (mounted) showAppSnack(context, 'تم تسجيل الصفحة في الختمة');
        }
        break;
      case 'surah':
        final ayahs = repo.ayahsOfPage(_page);
        if (ayahs.isNotEmpty) {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => SurahTextScreen(
                surahNumber: ayahs.first.surah,
                initialAyah: ayahs.first.number,
              ),
            ),
          );
        }
        break;
    }
  }

  Future<void> _shareText(String text) async {
    await SharePlus.instance.share(ShareParams(text: text));
  }

  @override
  Widget build(BuildContext context) {
    final repo = context.watch<QuranRepository>();
    final store = context.watch<UserStore>();
    final pageAyahs = repo.ayahsOfPage(_page);
    final pageSurah = pageAyahs.isNotEmpty ? pageAyahs.first.surah : 1;
    final surah = repo.surah(pageSurah);
    final current = _currentAyah(repo);

    return Scaffold(
      appBar: AppBar(
        title: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('سورة ${surah.arabicName}'),
            Text(
              'صفحة ${arabicDigits(_page)} · جزء ${arabicDigits(repo.juzOfPage(_page))}',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: _textMode ? 'عرض المصحف' : 'عرض النص',
            icon: Icon(_textMode ? Icons.image_outlined : Icons.text_fields),
            onPressed: () => setState(() => _textMode = !_textMode),
          ),
          IconButton(
            tooltip: 'حفظ الآية',
            icon: Icon(
              current != null && store.isBookmarked(current.surah, current.number)
                  ? Icons.bookmark
                  : Icons.bookmark_border,
            ),
            onPressed: _bookmarkCurrent,
          ),
          PopupMenuButton<String>(
            onSelected: _onMenu,
            itemBuilder: (_) => const [
              PopupMenuItem(value: 'jump', child: Text('الانتقال إلى…')),
              PopupMenuItem(value: 'surah', child: Text('عرض السورة كاملة')),
              PopupMenuItem(value: 'khatma', child: Text('تسجيل في الختمة')),
              PopupMenuItem(value: 'share', child: Text('مشاركة الصفحة')),
            ],
          ),
        ],
      ),
      body: Column(
        children: [
          if (_timelineLoading) const LinearProgressIndicator(minHeight: 2),
          Expanded(
            child: _textMode
                ? AnimatedBuilder(
                    animation: _audio,
                    builder: (_, _) => _buildText(repo, store, pageAyahs),
                  )
                : _buildMushaf(repo),
          ),
          AnimatedBuilder(
            animation: _audio,
            builder: (_, _) => _buildAudioBar(repo, store),
          ),
        ],
      ),
    );
  }

  Widget _buildMushaf(QuranRepository repo) {
    return PageView.builder(
      controller: _pageController,
      itemCount: AppConstants.totalPages,
      onPageChanged: _onPageChanged,
      itemBuilder: (context, index) {
        final page = index + 1;
        if (!repo.manifest.hasImage(page)) {
          return _MissingPageView(
            page: page,
            ayahs: repo.ayahsOfPage(page),
            onOpenText: () {
              setState(() => _textMode = true);
            },
          );
        }
        return Stack(
          children: [
            Positioned.fill(
              child: Container(
                color: Colors.white,
                padding: const EdgeInsets.all(6),
                child: InteractiveViewer(
                  minScale: 1,
                  maxScale: 6,
                  panEnabled: false,
                  child: Center(
                    child: Image.network(
                      AppConstants.pageImageUrl(page),
                      fit: BoxFit.contain,
                      loadingBuilder: (context, child, progress) {
                        if (progress == null) return child;
                        return const Center(child: CircularProgressIndicator());
                      },
                      errorBuilder: (_, _, _) => _MissingPageView(
                        page: page,
                        ayahs: repo.ayahsOfPage(page),
                        onOpenText: () => setState(() => _textMode = true),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            Positioned(
              bottom: 8,
              left: 0,
              right: 0,
              child: Center(
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.55),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    arabicDigits(page),
                    style: const TextStyle(color: Colors.white, fontSize: 12),
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildText(
    QuranRepository repo,
    UserStore store,
    List<Ayah> pageAyahs,
  ) {
    if (pageAyahs.isEmpty) {
      return const EmptyState(
        icon: Icons.text_snippet_outlined,
        title: 'لا يوجد نص لهذه الصفحة',
      );
    }
    final fontSize = 27 * store.fontScale;
    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 28),
      itemCount: pageAyahs.length,
      itemBuilder: (context, index) {
        final ayah = pageAyahs[index];
        final key = _ayahKeys.putIfAbsent(ayah.key, () => GlobalKey());
        return _TextAyah(
          key: key,
          ayah: ayah,
          currentWordId: _audio.currentWordId,
          fontSize: fontSize,
          onWordTap: _onWordTap,
          onActions: () => showAyahActions(context, ayah),
        );
      },
    );
  }

  Widget _buildAudioBar(QuranRepository repo, UserStore store) {
    final scheme = Theme.of(context).colorScheme;
    final word = _audio.currentWordId != null
        ? repo.wordById(_audio.currentWordId!)
        : null;
    final durationMs = _audio.duration.inMilliseconds;
    final value = durationMs > 0
        ? _audio.position.inMilliseconds.clamp(0, durationMs).toDouble()
        : 0.0;

    String status;
    if (_audio.error != null) {
      status = _audio.error!;
    } else if (word != null) {
      final surah = repo.surah(word.surah);
      status = '${word.text} · ${surah.arabicName} ${arabicDigits(word.ayah)}';
    } else if (_audio.loading) {
      status = 'جارٍ تحميل التلاوة…';
    } else if (_canPlay) {
      status = 'التلاوة جاهزة — اضغط تشغيل';
    } else {
      status = 'لا تتوفر تلاوة لهذه الصفحة';
    }

    return Material(
      color: scheme.surface,
      elevation: 10,
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 6, 12, 8),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Icon(
                    word != null ? Icons.graphic_eq : Icons.info_outline,
                    size: 16,
                    color: scheme.primary,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      status,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ),
                ],
              ),
              SliderTheme(
                data: SliderTheme.of(context).copyWith(
                  trackHeight: 2,
                  thumbShape:
                      const RoundSliderThumbShape(enabledThumbRadius: 6),
                  overlayShape:
                      const RoundSliderOverlayShape(overlayRadius: 14),
                ),
                child: Slider(
                  value: value,
                  max: durationMs > 0 ? durationMs.toDouble() : 1,
                  onChanged: _canPlay
                      ? (v) => _audio
                          .seek(Duration(milliseconds: v.round()))
                      : null,
                ),
              ),
              Row(
                children: [
                  IconButton(
                    tooltip: 'الصفحة السابقة',
                    onPressed: _page > 1
                        ? () => _goToPage(_page - 1)
                        : null,
                    icon: const Icon(Icons.skip_previous_rounded),
                  ),
                  if (_audio.loading)
                    const SizedBox(
                      width: 48,
                      height: 48,
                      child: Padding(
                        padding: EdgeInsets.all(12),
                        child: CircularProgressIndicator(strokeWidth: 2.5),
                      ),
                    )
                  else
                    IconButton.filled(
                      tooltip: _audio.playing ? 'إيقاف مؤقت' : 'تشغيل',
                      onPressed: _canPlay
                          ? () => _audio.playing ? _audio.pause() : _play()
                          : null,
                      icon: Icon(
                        _audio.playing
                            ? Icons.pause_rounded
                            : Icons.play_arrow_rounded,
                      ),
                    ),
                  IconButton(
                    tooltip: 'الصفحة التالية',
                    onPressed: _page < AppConstants.totalPages
                        ? () => _goToPage(_page + 1)
                        : null,
                    icon: const Icon(Icons.skip_next_rounded),
                  ),
                  PopupMenuButton<double>(
                    tooltip: 'سرعة التلاوة',
                    onSelected: _audio.setSpeed,
                    itemBuilder: (_) => const [
                      PopupMenuItem(value: 0.75, child: Text('0.75×')),
                      PopupMenuItem(value: 1.0, child: Text('1×')),
                      PopupMenuItem(value: 1.25, child: Text('1.25×')),
                      PopupMenuItem(value: 1.5, child: Text('1.5×')),
                    ],
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      child: Text(
                        '${_audio.speed}×',
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                    ),
                  ),
                  const Spacer(),
                  Text(
                    '${formatClock(_audio.position)} / ${formatClock(_audio.duration)}',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TextAyah extends StatelessWidget {
  const _TextAyah({
    super.key,
    required this.ayah,
    required this.currentWordId,
    required this.fontSize,
    required this.onWordTap,
    required this.onActions,
  });

  final Ayah ayah;
  final int? currentWordId;
  final double fontSize;
  final ValueChanged<QuranWord> onWordTap;
  final VoidCallback onActions;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final isBasmala = ayah.number == 0;
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 10),
      decoration: BoxDecoration(
        border: Border(
          bottom: BorderSide(
            color: scheme.outlineVariant.withValues(alpha: 0.35),
          ),
        ),
      ),
      child: Column(
        crossAxisAlignment:
            isBasmala ? CrossAxisAlignment.center : CrossAxisAlignment.stretch,
        children: [
          Wrap(
            alignment: isBasmala ? WrapAlignment.center : WrapAlignment.start,
            spacing: 1,
            runSpacing: 2,
            children: [
              for (final word in ayah.words)
                InkWell(
                  onTap: () => onWordTap(word),
                  onLongPress: onActions,
                  borderRadius: BorderRadius.circular(6),
                  child: Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 3, vertical: 2),
                    decoration: word.id == currentWordId
                        ? BoxDecoration(
                            color: AppThemeColors.gold.withValues(alpha: 0.35),
                            borderRadius: BorderRadius.circular(6),
                          )
                        : null,
                    child: Text(
                      word.text,
                      textDirection: TextDirection.rtl,
                      style: TextStyle(
                        fontFamily: 'Amiri',
                        fontSize: fontSize,
                        height: 1.85,
                        color: scheme.onSurface,
                      ),
                    ),
                  ),
                ),
            ],
          ),
          if (!isBasmala) ...[
            const SizedBox(height: 6),
            Row(
              children: [
                AyahNumberBadge(number: ayah.number),
                const Spacer(),
                IconButton(
                  visualDensity: VisualDensity.compact,
                  tooltip: 'خيارات الآية',
                  onPressed: onActions,
                  icon: const Icon(Icons.more_horiz, size: 20),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _MissingPageView extends StatelessWidget {
  const _MissingPageView({
    required this.page,
    required this.ayahs,
    required this.onOpenText,
  });

  final int page;
  final List<Ayah> ayahs;
  final VoidCallback onOpenText;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      color: scheme.surface,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(18, 16, 18, 28),
        children: [
          AppCard(
            color: scheme.tertiaryContainer.withValues(alpha: 0.5),
            child: Row(
              children: [
                Icon(Icons.info_outline, color: scheme.onTertiaryContainer),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'صورة الصفحة ${arabicDigits(page)} غير متوفرة في هذه النسخة. '
                    'يمكنك قراءتها بالنص أدناه.',
                    style: TextStyle(color: scheme.onTertiaryContainer),
                  ),
                ),
                TextButton(onPressed: onOpenText, child: const Text('وضع النص')),
              ],
            ),
          ),
          const SizedBox(height: 14),
          for (final ayah in ayahs)
            Padding(
              padding: const EdgeInsets.only(bottom: 18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    ayah.text,
                    textDirection: TextDirection.rtl,
                    style: const TextStyle(
                      fontFamily: 'Amiri',
                      fontSize: 26,
                      height: 1.9,
                    ),
                  ),
                  if (ayah.number > 0) ...[
                    const SizedBox(height: 6),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: AyahNumberBadge(number: ayah.number),
                    ),
                  ],
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _JumpSheet extends StatefulWidget {
  const _JumpSheet({required this.repo, required this.currentPage});

  final QuranRepository repo;
  final int currentPage;

  @override
  State<_JumpSheet> createState() => _JumpSheetState();
}

class _JumpSheetState extends State<_JumpSheet> {
  late int _surah;
  late final TextEditingController _ayahController;
  late final TextEditingController _pageController;
  late int _juz;

  @override
  void initState() {
    super.initState();
    var surah = widget.repo.surahs.first;
    for (final item in widget.repo.surahs) {
      if (item.startPage <= widget.currentPage) {
        surah = item;
      } else {
        break;
      }
    }
    _surah = surah.number;
    _juz = widget.repo.juzOfPage(widget.currentPage);
    _ayahController = TextEditingController(text: '1');
    _pageController =
        TextEditingController(text: widget.currentPage.toString());
  }

  @override
  void dispose() {
    _ayahController.dispose();
    _pageController.dispose();
    super.dispose();
  }

  void _go() {
    final page = int.tryParse(_pageController.text.trim());
    final ayah = int.tryParse(_ayahController.text.trim());
    int target;
    if (page != null && page >= 1 && page <= AppConstants.totalPages) {
      target = page;
    } else {
      target = widget.repo.pageOfAyah(_surah, ayah ?? 1);
    }
    Navigator.pop(context, target);
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: EdgeInsets.fromLTRB(
        20,
        0,
        20,
        MediaQuery.viewInsetsOf(context).bottom + 24,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'الانتقال',
            style: Theme.of(context)
                .textTheme
                .titleLarge
                ?.copyWith(fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 16),
          DropdownButtonFormField<int>(
            initialValue: _surah,
            isExpanded: true,
            decoration: const InputDecoration(labelText: 'السورة'),
            menuMaxHeight: 420,
            items: [
              for (final surah in widget.repo.surahs)
                DropdownMenuItem(
                  value: surah.number,
                  child: Text(
                    '${arabicDigits(surah.number)}. ${surah.arabicName}',
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
            ],
            onChanged: (value) {
              if (value == null) return;
              setState(() {
                _surah = value;
                _pageController.text =
                    widget.repo.pageOfSurah(value).toString();
              });
            },
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _ayahController,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'الآية'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: TextField(
                  controller: _pageController,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'الصفحة'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          DropdownButtonFormField<int>(
            initialValue: _juz,
            decoration: const InputDecoration(labelText: 'الجزء'),
            items: [
              for (var juz = 1; juz <= 30; juz++)
                DropdownMenuItem(
                  value: juz,
                  child: Text('الجزء ${arabicDigits(juz)}'),
                ),
            ],
            onChanged: (value) {
              if (value == null) return;
              setState(() {
                _juz = value;
                _pageController.text = (((value - 1) * 20) + 1).toString();
              });
            },
          ),
          const SizedBox(height: 20),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('إلغاء'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: FilledButton(
                  onPressed: _go,
                  style: FilledButton.styleFrom(
                    backgroundColor: scheme.primary,
                  ),
                  child: const Text('انتقل'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class AppThemeColors {
  AppThemeColors._();
  static const Color gold = Color(0xFFC9A227);
}
