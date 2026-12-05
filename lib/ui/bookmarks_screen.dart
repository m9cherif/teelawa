import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../core/arabic.dart';
import '../data/models.dart';
import '../data/quran_repository.dart';
import '../data/user_store.dart';
import 'reader_screen.dart';
import 'widgets.dart';

class BookmarksScreen extends StatelessWidget {
  const BookmarksScreen({super.key});

  Future<void> _clearAll(BuildContext context, UserStore store) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: const Text('حذف كل المحفوظات؟'),
        content: const Text('سيتم حذف جميع الآيات المحفوظة نهائيًا.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog, false),
            child: const Text('إلغاء'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialog, true),
            child: const Text('حذف'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    for (final bookmark in List<Bookmark>.from(store.bookmarks)) {
      await store.removeBookmark(bookmark.key);
    }
  }

  @override
  Widget build(BuildContext context) {
    final repo = context.watch<QuranRepository>();
    final store = context.watch<UserStore>();
    final bookmarks = store.bookmarks;
    final scheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text('المحفوظات'),
        actions: [
          if (bookmarks.isNotEmpty)
            IconButton(
              tooltip: 'حذف الكل',
              onPressed: () => _clearAll(context, store),
              icon: const Icon(Icons.delete_sweep_outlined),
            ),
        ],
      ),
      body: bookmarks.isEmpty
          ? EmptyState(
              icon: Icons.bookmark_border,
              title: 'لا توجد آيات محفوظة',
              subtitle: 'اضغط على أيقونة الحفظ أثناء القراءة لإضافة الآية هنا.',
              action: FilledButton.icon(
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => ReaderScreen(
                      initialPage: store.lastRead?.page ?? 1,
                    ),
                  ),
                ),
                icon: const Icon(Icons.menu_book_outlined),
                label: const Text('افتح المصحف'),
              ),
            )
          : ListView.builder(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
              itemCount: bookmarks.length,
              itemBuilder: (context, index) {
                final bookmark = bookmarks[index];
                final ayah = repo.ayah(bookmark.surah, bookmark.ayah);
                final surah = repo.surah(bookmark.surah);
                return Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Dismissible(
                    key: ValueKey(bookmark.key),
                    direction: DismissDirection.endToStart,
                    background: Container(
                      alignment: Alignment.centerLeft,
                      padding: const EdgeInsets.symmetric(horizontal: 24),
                      decoration: BoxDecoration(
                        color: scheme.errorContainer,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Icon(
                        Icons.delete_outline,
                        color: scheme.onErrorContainer,
                      ),
                    ),
                    onDismissed: (_) => store.removeBookmark(bookmark.key),
                    child: AppCard(
                      onTap: () => Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => ReaderScreen(
                            initialPage: bookmark.page,
                            initialSurah: bookmark.surah,
                            initialAyah: bookmark.ayah,
                          ),
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Row(
                            children: [
                              InfoPill(
                                icon: Icons.menu_book_outlined,
                                label: surah.arabicName,
                              ),
                              const SizedBox(width: 6),
                              InfoPill(
                                icon: Icons.format_list_numbered,
                                label: 'الآية ${arabicDigits(bookmark.ayah)}',
                              ),
                              const Spacer(),
                              IconButton(
                                visualDensity: VisualDensity.compact,
                                tooltip: 'إزالة',
                                onPressed: () =>
                                    store.removeBookmark(bookmark.key),
                                icon: const Icon(Icons.bookmark, size: 20),
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          Text(
                            ayah?.text ?? '',
                            maxLines: 4,
                            overflow: TextOverflow.ellipsis,
                            textDirection: TextDirection.rtl,
                            style: const TextStyle(
                              fontFamily: 'Amiri',
                              fontSize: 21,
                              height: 1.8,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            'صفحة ${arabicDigits(bookmark.page)}',
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
    );
  }
}
