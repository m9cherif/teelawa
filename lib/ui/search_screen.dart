import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../core/arabic.dart';
import '../data/models.dart';
import '../data/quran_repository.dart';
import 'ayah_actions.dart';
import 'reader_screen.dart';
import 'widgets.dart';

class SearchScreen extends StatefulWidget {
  const SearchScreen({super.key, this.initialQuery, this.autofocus = true});

  final String? initialQuery;
  final bool autofocus;

  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  final TextEditingController _controller = TextEditingController();
  Timer? _debounce;
  List<SearchHit> _hits = [];
  bool _hasQuery = false;

  static const _suggestions = [
    'الرحمن',
    'الصبر',
    'الوالدين',
    'العلم',
    'الشكر',
    'التقوى',
  ];

  @override
  void initState() {
    super.initState();
    final initial = widget.initialQuery?.trim();
    if (initial != null && initial.isNotEmpty) {
      _controller.text = initial;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _run(initial);
      });
    }
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _controller.dispose();
    super.dispose();
  }

  void _onChanged(String value) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 280), () {
      _run(value);
    });
  }

  void _run(String value) {
    final query = value.trim();
    if (query.isEmpty) {
      setState(() {
        _hits = [];
        _hasQuery = false;
      });
      return;
    }
    final repo = context.read<QuranRepository>();
    final hits = repo.search(query, limit: 80);
    if (!mounted) return;
    setState(() {
      _hits = hits;
      _hasQuery = true;
    });
  }

  void _applySuggestion(String value) {
    _controller.text = value;
    _controller.selection =
        TextSelection.collapsed(offset: value.length);
    _run(value);
  }

  void _open(SearchHit hit) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ReaderScreen(
          initialPage: hit.ayah.page,
          initialSurah: hit.ayah.surah,
          initialAyah: hit.ayah.number,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final repo = context.watch<QuranRepository>();
    final scheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(title: const Text('البحث في القرآن')),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
            child: TextField(
              controller: _controller,
              autofocus: widget.autofocus,
              textInputAction: TextInputAction.search,
              onChanged: _onChanged,
              onSubmitted: _run,
              decoration: InputDecoration(
                hintText: 'ابحث عن كلمة أو آية…',
                prefixIcon: const Icon(Icons.search_rounded),
                suffixIcon: _controller.text.isEmpty
                    ? null
                    : IconButton(
                        tooltip: 'مسح',
                        icon: const Icon(Icons.close),
                        onPressed: () {
                          _controller.clear();
                          _run('');
                        },
                      ),
              ),
            ),
          ),
          if (!_hasQuery)
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(24, 24, 24, 24),
                children: [
                  Icon(Icons.manage_search_rounded,
                      size: 64, color: scheme.primary),
                  const SizedBox(height: 12),
                  Text(
                    'ابحث في كلمات القرآن الكريم',
                    textAlign: TextAlign.center,
                    style: Theme.of(context)
                        .textTheme
                        .titleMedium
                        ?.copyWith(fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'يتجاهل البحث التشكيل واختلاف رسم الحروف، ويدعم عبارات من عدة كلمات.',
                    textAlign: TextAlign.center,
                    style: Theme.of(context)
                        .textTheme
                        .bodySmall
                        ?.copyWith(color: scheme.onSurfaceVariant),
                  ),
                  const SizedBox(height: 24),
                  Wrap(
                    alignment: WrapAlignment.center,
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final word in _suggestions)
                        ActionChip(
                          label: Text(word),
                          onPressed: () => _applySuggestion(word),
                        ),
                    ],
                  ),
                ],
              ),
            )
          else if (_hits.isEmpty)
            const Expanded(
              child: EmptyState(
                icon: Icons.search_off_rounded,
                title: 'لا توجد نتائج',
                subtitle: 'جرّب كلمة أقصر أو صيغة أخرى.',
              ),
            )
          else
            Expanded(
              child: ListView.builder(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                itemCount: _hits.length + 1,
                itemBuilder: (context, index) {
                  if (index == 0) {
                    return Padding(
                      padding: const EdgeInsets.fromLTRB(4, 4, 4, 10),
                      child: Text(
                        '${arabicDigits(_hits.length)} نتيجة',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    );
                  }
                  final hit = _hits[index - 1];
                  return _HitCard(
                    hit: hit,
                    repo: repo,
                    onTap: () => _open(hit),
                    onMore: () => showAyahActions(context, hit.ayah),
                  );
                },
              ),
            ),
        ],
      ),
    );
  }
}

class _HitCard extends StatelessWidget {
  const _HitCard({
    required this.hit,
    required this.repo,
    required this.onTap,
    required this.onMore,
  });

  final SearchHit hit;
  final QuranRepository repo;
  final VoidCallback onTap;
  final VoidCallback onMore;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final surah = repo.surah(hit.ayah.surah);
    final matched = hit.words.take(4).map((w) => w.text).toSet().join('، ');
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: AppCard(
        onTap: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              hit.ayah.text,
              maxLines: 4,
              overflow: TextOverflow.ellipsis,
              textDirection: TextDirection.rtl,
              style: const TextStyle(
                fontFamily: 'Amiri',
                fontSize: 21,
                height: 1.8,
              ),
            ),
            if (matched.isNotEmpty) ...[
              const SizedBox(height: 6),
              Text(
                'طابقت: $matched',
                style: Theme.of(context)
                    .textTheme
                    .bodySmall
                    ?.copyWith(color: scheme.onSurfaceVariant),
              ),
            ],
            const SizedBox(height: 8),
            Row(
              children: [
                InfoPill(
                  icon: Icons.menu_book_outlined,
                  label: surah.arabicName,
                ),
                const SizedBox(width: 6),
                InfoPill(
                  icon: Icons.format_list_numbered,
                  label: 'الآية ${arabicDigits(hit.ayah.number)}',
                ),
                const Spacer(),
                IconButton(
                  visualDensity: VisualDensity.compact,
                  tooltip: 'خيارات',
                  onPressed: onMore,
                  icon: const Icon(Icons.more_horiz),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
