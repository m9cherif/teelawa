import 'package:material_ui/material_ui.dart';

import 'about_screen.dart';
import 'ai_teacher_screen.dart';
import 'bookmarks_screen.dart';
import 'khatma_screen.dart';
import 'ocr_screen.dart';
import 'settings_screen.dart';
import 'widgets.dart';

class MoreScreen extends StatelessWidget {
  const MoreScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: const Text('المزيد')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 28),
        children: [
          AppCard(
            color: scheme.primaryContainer.withValues(alpha: 0.5),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: scheme.primary.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Icon(Icons.menu_book_rounded,
                      size: 34, color: scheme.primary),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'تلاوة',
                        style: Theme.of(context)
                            .textTheme
                            .titleLarge
                            ?.copyWith(fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'مصحف رقمي للقراءة والحفظ والتلاوة',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
                const InfoPill(icon: Icons.tag, label: '1.0.0'),
              ],
            ),
          ),
          const SizedBox(height: 18),
          const SectionHeader(title: 'أدوات', icon: Icons.apps_rounded),
          AppCard(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                _MoreTile(
                  icon: Icons.bookmark_border,
                  title: 'المحفوظات',
                  subtitle: 'الآيات التي حفظتها',
                  onTap: () => _push(context, const BookmarksScreen()),
                ),
                _MoreTile(
                  icon: Icons.event_available_outlined,
                  title: 'الختمة',
                  subtitle: 'خطة لختم القرآن في وقت محدد',
                  onTap: () => _push(context, const KhatmaScreen()),
                ),
                _MoreTile(
                  icon: Icons.document_scanner_outlined,
                  title: 'مسح نص',
                  subtitle: 'استخراج النص من صورة',
                  onTap: () => _push(context, const OcrScreen()),
                ),
                _MoreTile(
                  icon: Icons.auto_awesome,
                  title: 'المعلم الذكي',
                  subtitle: 'تفسير وشرح بإشراف الذكاء الاصطناعي',
                  onTap: () => _push(context, const AiTeacherScreen()),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          const SectionHeader(title: 'التطبيق', icon: Icons.settings_outlined),
          AppCard(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                _MoreTile(
                  icon: Icons.settings_outlined,
                  title: 'الإعدادات',
                  subtitle: 'المظهر وحجم الخط والصوت',
                  onTap: () => _push(context, const SettingsScreen()),
                ),
                _MoreTile(
                  icon: Icons.info_outline,
                  title: 'عن التطبيق',
                  subtitle: 'المصادر والتراخيص',
                  onTap: () => _push(context, const AboutScreen()),
                ),
              ],
            ),
          ),
          const SizedBox(height: 22),
          Text(
            'صُنع بعناية لخدمة كتاب الله',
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

  void _push(BuildContext context, Widget screen) {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => screen),
    );
  }
}

class _MoreTile extends StatelessWidget {
  const _MoreTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return ListTile(
      leading: Container(
        padding: const EdgeInsets.all(9),
        decoration: BoxDecoration(
          color: scheme.primary.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Icon(icon, color: scheme.primary, size: 22),
      ),
      title: Text(title),
      subtitle: Text(subtitle),
      trailing: const Icon(Icons.chevron_left),
      onTap: onTap,
    );
  }
}
