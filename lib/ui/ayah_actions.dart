import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';

import '../core/arabic.dart';
import '../data/models.dart';
import '../data/quran_repository.dart';
import '../data/user_store.dart';
import 'ai_teacher_screen.dart';
import 'memorize_screen.dart';
import 'reader_screen.dart';
import 'surah_text_screen.dart';
import 'recite_screen.dart';
import 'widgets.dart';

Future<void> showAyahActions(BuildContext context, Ayah ayah) async {
  final repo = context.read<QuranRepository>();
  final store = context.read<UserStore>();
  final surah = repo.surah(ayah.surah);

  await showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (sheetContext) {
      return SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'سورة ${surah.arabicName}'
                '${ayah.number > 0 ? ' · الآية ${arabicDigits(ayah.number)}' : ''}',
                style: Theme.of(sheetContext)
                    .textTheme
                    .titleMedium
                    ?.copyWith(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 8),
              Text(
                ayah.text,
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                textDirection: TextDirection.rtl,
                style: TextStyle(
                  fontFamily: 'Amiri',
                  fontSize: 20,
                  height: 1.8,
                  color: Theme.of(sheetContext).colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 18),
              GridView.count(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                crossAxisCount: 3,
                childAspectRatio: 1.35,
                mainAxisSpacing: 10,
                crossAxisSpacing: 10,
                children: [
                  _ActionTile(
                    icon: Icons.play_circle_outline,
                    label: 'استماع',
                    onTap: () {
                      Navigator.pop(sheetContext);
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
                  ),
                  _ActionTile(
                    icon: Icons.menu_book_outlined,
                    label: 'المصحف',
                    onTap: () {
                      Navigator.pop(sheetContext);
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => ReaderScreen(
                            initialPage: ayah.page,
                            initialSurah: ayah.surah,
                            initialAyah: ayah.number,
                          ),
                        ),
                      );
                    },
                  ),
                  _ActionTile(
                    icon: store.isBookmarked(ayah.surah, ayah.number)
                        ? Icons.bookmark
                        : Icons.bookmark_border,
                    label: store.isBookmarked(ayah.surah, ayah.number)
                        ? 'إزالة الحفظ'
                        : 'حفظ',
                    onTap: () async {
                      Navigator.pop(sheetContext);
                      final added = await store.toggleBookmark(
                        surah: ayah.surah,
                        ayah: ayah.number,
                        page: ayah.page,
                      );
                      if (context.mounted) {
                        showAppSnack(
                          context,
                          added ? 'تم حفظ الآية' : 'تمت إزالة الآية من المحفوظات',
                        );
                      }
                    },
                  ),
                  _ActionTile(
                    icon: Icons.copy_rounded,
                    label: 'نسخ',
                    onTap: () async {
                      Navigator.pop(sheetContext);
                      await Clipboard.setData(
                        ClipboardData(
                          text:
                              '${ayah.text}\n\n— سورة ${surah.arabicName}'
                              '${ayah.number > 0 ? '، الآية ${arabicDigits(ayah.number)}' : ''}',
                        ),
                      );
                      if (context.mounted) showAppSnack(context, 'تم نسخ الآية');
                    },
                  ),
                  _ActionTile(
                    icon: Icons.share_outlined,
                    label: 'مشاركة',
                    onTap: () async {
                      Navigator.pop(sheetContext);
                      await SharePlus.instance.share(
                        ShareParams(
                          subject: 'سورة ${surah.arabicName}',
                          text:
                              '${ayah.text}\n\n— سورة ${surah.arabicName}'
                              '${ayah.number > 0 ? '، الآية ${arabicDigits(ayah.number)}' : ''}',
                        ),
                      );
                    },
                  ),
                  _ActionTile(
                    icon: Icons.mic_none_rounded,
                    label: 'تلاوة',
                    onTap: () {
                      Navigator.pop(sheetContext);
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => ReciteScreen(
                            surah: ayah.surah,
                            ayah: ayah.number,
                          ),
                        ),
                      );
                    },
                  ),
                  _ActionTile(
                    icon: Icons.psychology_alt_outlined,
                    label: 'تحفيظ',
                    onTap: () {
                      Navigator.pop(sheetContext);
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => MemorizeScreen(
                            surah: ayah.surah,
                            startAyah: ayah.number,
                          ),
                        ),
                      );
                    },
                  ),
                  _ActionTile(
                    icon: Icons.auto_awesome_outlined,
                    label: 'تفسير',
                    onTap: () {
                      Navigator.pop(sheetContext);
                      final prompt =
                          'أريد تفسيرًا موجزًا وواضحًا للآية الكريمة:\n'
                          '«${ayah.text}»\n'
                          '(سورة ${surah.arabicName}'
                          '${ayah.number > 0 ? '، الآية ${arabicDigits(ayah.number)}' : ''}).\n'
                          'اذكر المعنى الإجمالي، وأسباب النزول إن وُجدت، وأهم الفوائد والهدايات.';
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => AiTeacherScreen(
                            initialPrompt: prompt,
                            title: 'تفسير الآية',
                          ),
                        ),
                      );
                    },
                  ),
                  _ActionTile(
                    icon: Icons.format_list_numbered_rounded,
                    label: 'السورة كاملة',
                    onTap: () {
                      Navigator.pop(sheetContext);
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => SurahTextScreen(
                            surahNumber: ayah.surah,
                            initialAyah: ayah.number,
                          ),
                        ),
                      );
                    },
                  ),
                ],
              ),
            ],
          ),
        ),
      );
    },
  );
}

class _ActionTile extends StatelessWidget {
  const _ActionTile({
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
      color: scheme.surfaceContainerHigh.withValues(alpha: 0.6),
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.all(8),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, color: scheme.primary),
              const SizedBox(height: 6),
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
