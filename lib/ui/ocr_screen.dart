import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';

import '../core/arabic.dart';
import '../services/smart_api.dart';
import 'ai_teacher_screen.dart';
import 'search_screen.dart';
import 'widgets.dart';

class OcrScreen extends StatefulWidget {
  const OcrScreen({super.key});

  @override
  State<OcrScreen> createState() => _OcrScreenState();
}

class _OcrScreenState extends State<OcrScreen> {
  Uint8List? _image;
  String _mime = 'image/jpeg';
  String _text = '';
  String? _error;
  bool _busy = false;
  String _language = 'auto';

  Future<void> _pick() async {
    final files = await FilePicker.pickFiles(type: FileType.image);
    if (files.isEmpty) return;
    final file = files.first;
    final bytes = await file.readAsBytes();
    if (bytes.isEmpty) return;
    final name = file.name.toLowerCase();
    final mime = name.endsWith('.png')
        ? 'image/png'
        : name.endsWith('.webp')
            ? 'image/webp'
            : name.endsWith('.heic')
                ? 'image/heic'
                : 'image/jpeg';
    setState(() {
      _image = bytes;
      _mime = mime;
      _text = '';
      _error = null;
    });
    await _scan();
  }

  Future<void> _scan() async {
    final image = _image;
    if (image == null || _busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final api = context.read<SmartApi>();
      final result = await api.ocr(image, mime: _mime, language: _language);
      if (!mounted) return;
      setState(() {
        _text = result.text.trim();
        _error = _text.isEmpty ? 'لم يتم التعرف على نص واضح في الصورة.' : null;
      });
    } on ApiException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } catch (_) {
      if (mounted) setState(() => _error = 'تعذّر الاتصال بخدمة المسح.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _copy() async {
    if (_text.isEmpty) return;
    await Clipboard.setData(ClipboardData(text: _text));
    if (mounted) showAppSnack(context, 'تم نسخ النص');
  }

  Future<void> _share() async {
    if (_text.isEmpty) return;
    await SharePlus.instance.share(ShareParams(text: _text));
  }

  void _search() {
    final words = tokenizeArabic(_text).take(6).join(' ');
    if (words.isEmpty) return;
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => SearchScreen(initialQuery: words),
      ),
    );
  }

  void _askTeacher() {
    if (_text.isEmpty) return;
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => AiTeacherScreen(
          title: 'شرح نص ممسوح',
          initialPrompt:
              'هذا نص استخرجته من صورة. اشرحه وبيّن إن كان من القرآن أو الحديث، '
              'واذكر المعاني والفوائد بإيجاز:\n\n$_text',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(
        title: const Text('مسح نص'),
        actions: [
          IconButton(
            tooltip: 'اختيار صورة',
            onPressed: _busy ? null : _pick,
            icon: const Icon(Icons.add_photo_alternate_outlined),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
        children: [
          if (_image == null)
            AppCard(
              child: Column(
                children: [
                  Icon(Icons.document_scanner_outlined,
                      size: 56, color: scheme.primary),
                  const SizedBox(height: 12),
                  Text(
                    'استخرج النص من صورة',
                    style: Theme.of(context)
                        .textTheme
                        .titleMedium
                        ?.copyWith(fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'اختر صورة لصفحة مصحف أو كتاب، وسيتم تحويلها إلى نص قابل للبحث والنسخ.',
                    textAlign: TextAlign.center,
                    style: Theme.of(context)
                        .textTheme
                        .bodySmall
                        ?.copyWith(color: scheme.onSurfaceVariant),
                  ),
                  const SizedBox(height: 18),
                  FilledButton.icon(
                    onPressed: _pick,
                    icon: const Icon(Icons.photo_library_outlined),
                    label: const Text('اختيار صورة'),
                    style: FilledButton.styleFrom(
                      minimumSize: const Size.fromHeight(48),
                    ),
                  ),
                ],
              ),
            )
          else ...[
            AppCard(
              padding: EdgeInsets.zero,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  ClipRRect(
                    borderRadius:
                        const BorderRadius.vertical(top: Radius.circular(20)),
                    child: Image.memory(
                      _image!,
                      height: 220,
                      fit: BoxFit.cover,
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
                    child: Row(
                      children: [
                        Expanded(
                          child: DropdownButtonFormField<String>(
                            initialValue: _language,
                            isDense: true,
                            decoration:
                                const InputDecoration(labelText: 'اللغة'),
                            items: const [
                              DropdownMenuItem(
                                  value: 'auto', child: Text('تلقائي')),
                              DropdownMenuItem(
                                  value: 'ar', child: Text('العربية')),
                              DropdownMenuItem(
                                  value: 'en', child: Text('الإنجليزية')),
                            ],
                            onChanged: _busy
                                ? null
                                : (value) {
                                    if (value == null) return;
                                    setState(() => _language = value);
                                    _scan();
                                  },
                          ),
                        ),
                        const SizedBox(width: 8),
                        OutlinedButton.icon(
                          onPressed: _busy ? null : _pick,
                          icon: const Icon(Icons.refresh),
                          label: const Text('تغيير'),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            if (_busy)
              AppCard(
                child: Row(
                  children: [
                    const SizedBox(
                      width: 22,
                      height: 22,
                      child: CircularProgressIndicator(strokeWidth: 2.4),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Text(
                        'جارٍ التعرف على النص…',
                        style: Theme.of(context).textTheme.bodyMedium,
                      ),
                    ),
                  ],
                ),
              )
            else if (_error != null)
              AppCard(
                color: scheme.errorContainer.withValues(alpha: 0.5),
                child: Column(
                  children: [
                    Row(
                      children: [
                        Icon(Icons.error_outline,
                            color: scheme.onErrorContainer),
                        const SizedBox(width: 10),
                        Expanded(child: Text(_error!)),
                      ],
                    ),
                    const SizedBox(height: 10),
                    FilledButton.tonalIcon(
                      onPressed: _scan,
                      icon: const Icon(Icons.refresh),
                      label: const Text('إعادة المحاولة'),
                    ),
                  ],
                ),
              )
            else if (_text.isNotEmpty)
              AppCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Icon(Icons.text_snippet_outlined,
                            color: scheme.primary),
                        const SizedBox(width: 8),
                        Text(
                          'النص المستخرج',
                          style: Theme.of(context)
                              .textTheme
                              .titleSmall
                              ?.copyWith(fontWeight: FontWeight.bold),
                        ),
                        const Spacer(),
                        IconButton(
                          tooltip: 'نسخ',
                          onPressed: _copy,
                          icon: const Icon(Icons.copy_rounded),
                        ),
                        IconButton(
                          tooltip: 'مشاركة',
                          onPressed: _share,
                          icon: const Icon(Icons.share_outlined),
                        ),
                      ],
                    ),
                    const Divider(),
                    SelectableText(
                      _text,
                      textDirection: TextDirection.rtl,
                      style: const TextStyle(
                        fontFamily: 'Amiri',
                        fontSize: 20,
                        height: 1.8,
                      ),
                    ),
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        Expanded(
                          child: FilledButton.tonalIcon(
                            onPressed: _search,
                            icon: const Icon(Icons.search),
                            label: const Text('ابحث في القرآن'),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: FilledButton.tonalIcon(
                            onPressed: _askTeacher,
                            icon: const Icon(Icons.auto_awesome),
                            label: const Text('اسأل المعلم'),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
          ],
        ],
      ),
    );
  }
}
