import 'dart:async';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../core/arabic.dart';
import '../data/quran_repository.dart';
import '../services/smart_api.dart';
import '../services/stt_service.dart';
import 'reader_screen.dart';
import 'widgets.dart';

class ReciteScreen extends StatefulWidget {
  const ReciteScreen({
    super.key,
    required this.surah,
    required this.ayah,
  });

  final int surah;
  final int ayah;

  @override
  State<ReciteScreen> createState() => _ReciteScreenState();
}

class _ReciteScreenState extends State<ReciteScreen> {
  final SttService _stt = SttService();
  final SmartApi _api = SmartApi();

  StreamSubscription<Uint8List>? _sub;
  LiveSttSession? _session;
  BytesBuilder _pcm = BytesBuilder(copy: false);
  Timer? _timer;

  bool _recording = false;
  bool _busy = false;
  int _seconds = 0;
  String _transcript = '';
  String? _error;
  RecitationDiff? _diff;

  @override
  void dispose() {
    _timer?.cancel();
    _sub?.cancel();
    _session?.stop();
    _stt.dispose();
    _api.dispose();
    super.dispose();
  }

  Future<void> _start() async {
    if (_recording || _busy) return;
    setState(() {
      _error = null;
      _transcript = '';
      _diff = null;
      _seconds = 0;
    });
    final allowed = await _stt.hasPermission();
    if (!allowed) {
      if (!mounted) return;
      setState(() => _error = 'نحتاج إذن الميكروفون لتسجيل تلاوتك.');
      return;
    }
    final stream = await _stt.startStream();
    if (stream == null) {
      if (!mounted) return;
      setState(() => _error = 'تعذر بدء التسجيل على هذا الجهاز.');
      return;
    }
    _pcm = BytesBuilder(copy: false);
    _session = LiveSttSession(
      api: _api,
      onText: (text) {
        if (mounted) setState(() => _transcript = text);
      },
    );
    _sub = stream.listen(
      (chunk) {
        _pcm.add(chunk);
        _session?.add(chunk);
      },
      onError: (_) {},
    );
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() => _seconds++);
    });
    if (!mounted) return;
    setState(() => _recording = true);
  }

  Future<void> _stop() async {
    if (!_recording) return;
    _timer?.cancel();
    _timer = null;
    setState(() => _recording = false);
    _session?.stop();
    await _sub?.cancel();
    _sub = null;
    await _stt.stop();
    final bytes = _pcm.takeBytes();
    if (bytes.length < 3200) {
      if (mounted) {
        setState(() => _error = 'التسجيل قصير جدًا، حاول مرة أخرى.');
      }
      return;
    }
    if (mounted) setState(() => _busy = true);
    try {
      final wav = wavFromPcm16(bytes);
      final result = await _api.transcribeBytes(wav, filename: 'recite.wav');
      if (!mounted) return;
      _applyResult(result.text);
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error.message;
        _busy = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _error = 'تعذر تحليل التسجيل. تحقق من الاتصال.';
        _busy = false;
      });
    }
  }

  void _applyResult(String text) {
    final repo = context.read<QuranRepository>();
    final ayah = repo.ayah(widget.surah, widget.ayah);
    final expected = tokenizeArabic(ayah?.text ?? '');
    final heard = tokenizeArabic(text);
    setState(() {
      _transcript = text;
      _diff = alignRecitation(expected, heard);
      _busy = false;
    });
  }

  Future<void> _upload() async {
    if (_recording || _busy) return;
    setState(() {
      _error = null;
      _busy = true;
    });
    try {
      final files = await FilePicker.pickFiles(type: FileType.audio);
      if (files.isEmpty) {
        if (mounted) setState(() => _busy = false);
        return;
      }
      final file = files.first;
      final bytes = await file.readAsBytes();
      if (bytes.isEmpty) {
        if (mounted) setState(() => _busy = false);
        return;
      }
      final result = await _api.transcribeBytes(
        bytes,
        filename: file.name,
      );
      if (!mounted) return;
      _applyResult(result.text);
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error.message;
        _busy = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _error = 'تعذر قراءة الملف الصوتي.';
        _busy = false;
      });
    }
  }

  void _listen() {
    final repo = context.read<QuranRepository>();
    final ayah = repo.ayah(widget.surah, widget.ayah);
    if (ayah == null) return;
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
  }

  @override
  Widget build(BuildContext context) {
    final repo = context.watch<QuranRepository>();
    final ayah = repo.ayah(widget.surah, widget.ayah);
    final surah = repo.surah(widget.surah);
    final scheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text('تلاوة الآية'),
        actions: [
          IconButton(
            tooltip: 'استماع',
            onPressed: _listen,
            icon: const Icon(Icons.headphones_outlined),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(18, 14, 18, 30),
        children: [
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    InfoPill(
                      label: 'سورة ${surah.arabicName}',
                      icon: Icons.menu_book_outlined,
                    ),
                    const SizedBox(width: 8),
                    InfoPill(
                      icon: Icons.format_list_numbered,
                      label: 'الآية ${arabicDigits(widget.ayah)}',
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Text(
                  ayah?.text ?? '',
                  textAlign: TextAlign.center,
                  textDirection: TextDirection.rtl,
                  style: const TextStyle(
                    fontFamily: 'Amiri',
                    fontSize: 26,
                    height: 1.95,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          Center(
            child: _MicButton(
              recording: _recording,
              busy: _busy,
              seconds: _seconds,
              onTap: _recording ? _stop : _start,
            ),
          ),
          const SizedBox(height: 10),
          Center(
            child: Text(
              _recording
                  ? 'جارٍ التسجيل… اضغط لإيقاف'
                  : _busy
                      ? 'جارٍ التحقق من التلاوة…'
                      : 'اضغط على الميكروفون وابدأ التلاوة',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ),
          if (_error != null) ...[
            const SizedBox(height: 14),
            AppCard(
              color: scheme.errorContainer,
              child: Row(
                children: [
                  Icon(Icons.error_outline, color: scheme.onErrorContainer),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      _error!,
                      style: TextStyle(color: scheme.onErrorContainer),
                    ),
                  ),
                ],
              ),
            ),
          ],
          if (_transcript.trim().isNotEmpty) ...[
            const SizedBox(height: 16),
            SectionHeader(title: 'ما سمعه المحرك'),
            AppCard(
              child: Text(
                _transcript,
                textDirection: TextDirection.rtl,
                style: const TextStyle(
                  fontFamily: 'Amiri',
                  fontSize: 20,
                  height: 1.8,
                ),
              ),
            ),
          ],
          if (_diff != null) ...[
            const SizedBox(height: 16),
            SectionHeader(title: 'النتيجة'),
            _ResultCard(diff: _diff!),
          ],
          const SizedBox(height: 20),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _recording || _busy ? null : _upload,
                  icon: const Icon(Icons.upload_file_outlined),
                  label: const Text('رفع تسجيل'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: FilledButton.icon(
                  onPressed: _recording || _busy
                      ? null
                      : () {
                          setState(() {
                            _transcript = '';
                            _diff = null;
                            _error = null;
                          });
                          _start();
                        },
                  icon: const Icon(Icons.refresh_rounded),
                  label: const Text('إعادة المحاولة'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Text(
            'نصيحة: اختر مكانًا هادئًا واقترب من الميكروفون، وتلو الآية بتأنٍّ.',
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

class _MicButton extends StatelessWidget {
  const _MicButton({
    required this.recording,
    required this.busy,
    required this.seconds,
    required this.onTap,
  });

  final bool recording;
  final bool busy;
  final int seconds;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Column(
      children: [
        GestureDetector(
          onTap: busy ? null : onTap,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 250),
            width: 108,
            height: 108,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: recording ? scheme.error : scheme.primary,
              boxShadow: [
                BoxShadow(
                  color: (recording ? scheme.error : scheme.primary)
                      .withValues(alpha: 0.35),
                  blurRadius: recording ? 28 : 14,
                  spreadRadius: recording ? 8 : 2,
                ),
              ],
            ),
            child: busy
                ? const Padding(
                    padding: EdgeInsets.all(34),
                    child: CircularProgressIndicator(
                      strokeWidth: 3,
                      color: Colors.white,
                    ),
                  )
                : Icon(
                    recording ? Icons.stop_rounded : Icons.mic_rounded,
                    color: Colors.white,
                    size: 48,
                  ),
          ),
        ),
        if (recording) ...[
          const SizedBox(height: 10),
          Text(
            '${arabicDigits(seconds ~/ 60).padLeft(2, '٠')}:'
            '${arabicDigits(seconds % 60).padLeft(2, '٠')}',
            style: const TextStyle(
              fontFeatures: [FontFeature.tabularFigures()],
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ],
    );
  }
}

class _ResultCard extends StatelessWidget {
  const _ResultCard({required this.diff});

  final RecitationDiff diff;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final color = diff.score >= 0.9
        ? scheme.primary
        : diff.score >= 0.6
            ? scheme.tertiary
            : scheme.error;
    return AppCard(
      child: Column(
        children: [
          Row(
            children: [
              SizedBox(
                width: 74,
                height: 74,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    CircularProgressIndicator(
                      value: diff.score,
                      strokeWidth: 6,
                      color: color,
                      backgroundColor:
                          scheme.outlineVariant.withValues(alpha: 0.3),
                    ),
                    Text(
                      '${(diff.score * 100).round()}%',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        color: color,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      diff.grade,
                      style: Theme.of(context)
                          .textTheme
                          .titleMedium
                          ?.copyWith(
                            fontWeight: FontWeight.bold,
                            color: color,
                          ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'الكلمات الصحيحة: ${arabicDigits(diff.correct)} من ${arabicDigits(diff.total)}',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (diff.missed.isNotEmpty) ...[
            const SizedBox(height: 14),
            Align(
              alignment: Alignment.centerRight,
              child: Text(
                'كلمات لم تُلتقط جيدًا:',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ),
            const SizedBox(height: 6),
            Wrap(
              alignment: WrapAlignment.end,
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final word in diff.missed.take(12))
                  Chip(
                    label: Text(
                      word,
                      style: const TextStyle(fontFamily: 'Amiri'),
                    ),
                    visualDensity: VisualDensity.compact,
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
