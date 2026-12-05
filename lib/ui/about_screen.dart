import 'package:material_ui/material_ui.dart';

import 'widgets.dart';

class AboutScreen extends StatelessWidget {
  const AboutScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: const Text('عن التطبيق')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(18, 16, 18, 30),
        children: [
          Column(
            children: [
              Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [
                      scheme.primary,
                      scheme.primary.withValues(alpha: 0.65),
                    ],
                  ),
                  borderRadius: BorderRadius.circular(26),
                ),
                child: const Icon(
                  Icons.menu_book_rounded,
                  size: 54,
                  color: Colors.white,
                ),
              ),
              const SizedBox(height: 14),
              Text(
                'تلاوة',
                style: Theme.of(context)
                    .textTheme
                    .headlineSmall
                    ?.copyWith(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 4),
              Text(
                'الإصدار 1.0.0',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
          ),
          const SizedBox(height: 22),
          AppCard(
            child: Text(
              'تلاوة تطبيق للقرآن الكريم يجمع بين مصحف للقراءة، '
              'والتلاوة المتزامنة مع الكلمات، وأدوات للحفظ والمراجعة، '
              'ومسح النص من الصور، ومعلم ذكي يساعد على التدبر والفهم.',
              style: Theme.of(context)
                  .textTheme
                  .bodyMedium
                  ?.copyWith(height: 1.8),
            ),
          ),
          const SizedBox(height: 18),
          const SectionHeader(title: 'المصادر', icon: Icons.link),
          AppCard(
            padding: EdgeInsets.zero,
            child: Column(
              children: const [
                ListTile(
                  leading: Icon(Icons.image_outlined),
                  title: Text('صور المصحف والبيانات'),
                  subtitle: Text('مشروع flutter_quran_data'),
                ),
                Divider(height: 1),
                ListTile(
                  leading: Icon(Icons.text_fields),
                  title: Text('الخط'),
                  subtitle: Text('خط أميري (Amiri)'),
                ),
                Divider(height: 1),
                ListTile(
                  leading: Icon(Icons.smart_toy_outlined),
                  title: Text('الخدمات الذكية'),
                  subtitle: Text('smart.chrif.net — OCR و STT و AI'),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          const SectionHeader(title: 'ملاحظات', icon: Icons.info_outline),
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _bullet(context, 'الصوت متاح للصفحات المتوفرة فقط، ويمكن ضبط مصدر آخر من الإعدادات.'),
                _bullet(context, 'نتائج التعرف الصوتي والذكاء الاصطناعي استرشادية، فتحقق من النصوص.'),
                _bullet(context, 'بيانات التطبيق تعمل دون اتصال، وتحتاج الشبكة للمزايا الذكية والصوت عن بعد.'),
              ],
            ),
          ),
          const SizedBox(height: 24),
          Text(
            '﴿ وَلَقَدْ يَسَّرْنَا الْقُرْآنَ لِلذِّكْرِ فَهَلْ مِن مُّدَّكِرٍ ﴾',
            textAlign: TextAlign.center,
            textDirection: TextDirection.rtl,
            style: TextStyle(
              fontFamily: 'Amiri',
              fontSize: 22,
              height: 1.9,
              color: scheme.primary,
            ),
          ),
        ],
      ),
    );
  }

  Widget _bullet(BuildContext context, String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Padding(
            padding: EdgeInsets.only(top: 6),
            child: Icon(Icons.circle, size: 6),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              text,
              style: Theme.of(context)
                  .textTheme
                  .bodySmall
                  ?.copyWith(height: 1.7),
            ),
          ),
        ],
      ),
    );
  }
}
