import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../services/smart_api.dart';
import 'widgets.dart';

class AiTeacherScreen extends StatefulWidget {
  const AiTeacherScreen({
    super.key,
    this.initialPrompt,
    this.title = 'المعلم الذكي',
  });

  final String? initialPrompt;
  final String title;

  @override
  State<AiTeacherScreen> createState() => _AiTeacherScreenState();
}

class _AiTeacherScreenState extends State<AiTeacherScreen> {
  static const _systemPrompt =
      'أنت «تلاوة»، مساعد قرآني موثوق يجيب بالعربية الفصحى الواضحة. '
      'اعتمد على القرآن الكريم والتفسير المعتمد (ابن كثير، السعدي، الطبري) '
      'وعلى الأحاديث الصحيحة عند الحاجة، واذكر المصدر باختصار. '
      'كن لطيفًا ومختصرًا، ونظّم الإجابة بعناوين أو نقاط عند طولها. '
      'لا تفتِ في المسائل الخلافية، ونبّه بلطف إلى سؤال أهل العلم عند الحاجة.';

  final SmartApi _api = SmartApi();
  final TextEditingController _input = TextEditingController();
  final ScrollController _scroll = ScrollController();
  final List<ChatMessage> _messages = [];
  bool _sending = false;
  bool _started = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _messages.add(const ChatMessage('system', _systemPrompt));
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final prompt = widget.initialPrompt?.trim();
      if (prompt != null && prompt.isNotEmpty && !_started) {
        _started = true;
        _send(prompt);
      }
    });
  }

  @override
  void dispose() {
    _api.dispose();
    _input.dispose();
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _send([String? text]) async {
    if (_sending) return;
    final content = (text ?? _input.text).trim();
    if (content.isEmpty) return;
    _input.clear();
    setState(() {
      _messages.add(ChatMessage('user', content));
      _sending = true;
      _error = null;
    });
    _scrollToBottom();
    try {
      final reply = await _api.chat(messages: _messages);
      if (!mounted) return;
      setState(() {
        _messages.add(ChatMessage('assistant', reply));
        _sending = false;
      });
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error.message;
        _sending = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _error = 'حدث خطأ غير متوقع. تحقق من الاتصال وحاول مجددًا.';
        _sending = false;
      });
    }
    _scrollToBottom();
  }

  void _retry() {
    final lastUser = _messages.lastWhere(
      (m) => m.role == 'user',
      orElse: () => const ChatMessage('user', ''),
    );
    if (lastUser.content.isEmpty) return;
    setState(() {
      _messages.removeLast();
      _error = null;
    });
    _send(lastUser.content);
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scroll.hasClients) return;
      _scroll.animateTo(
        _scroll.position.maxScrollExtent,
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeOut,
      );
    });
  }

  void _reset() {
    setState(() {
      _messages
        ..clear()
        ..add(const ChatMessage('system', _systemPrompt));
      _error = null;
      _sending = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final visible = _messages.where((m) => m.role != 'system').toList();
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.title),
        actions: [
          IconButton(
            tooltip: 'محادثة جديدة',
            onPressed: visible.isEmpty ? null : _reset,
            icon: const Icon(Icons.restart_alt),
          ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: visible.isEmpty && !_sending
                ? _EmptyChat(onPick: _send)
                : ListView.builder(
                    controller: _scroll,
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
                    itemCount: visible.length + (_sending ? 1 : 0),
                    itemBuilder: (context, index) {
                      if (index >= visible.length) {
                        return const _TypingBubble();
                      }
                      return _ChatBubble(message: visible[index]);
                    },
                  ),
          ),
          if (_error != null)
            _ErrorBar(message: _error!, onRetry: _retry),
          _Composer(
            controller: _input,
            sending: _sending,
            onSend: _send,
          ),
        ],
      ),
    );
  }
}

class _EmptyChat extends StatelessWidget {
  const _EmptyChat({required this.onPick});

  final ValueChanged<String> onPick;

  static const _prompts = [
    'اشرح لي سورة الفاتحة شرحًا مبسطًا.',
    'أعطني خطة لحفظ جزء عم في شهر.',
    'ما فضل تلاوة القرآن الكريم؟',
    'فسّر لي آية الكرسي مع فوائدها.',
  ];

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return ListView(
      padding: const EdgeInsets.fromLTRB(24, 32, 24, 24),
      children: [
        Icon(Icons.auto_awesome, size: 56, color: scheme.primary),
        const SizedBox(height: 16),
        Text(
          'المعلم الذكي',
          textAlign: TextAlign.center,
          style: Theme.of(context)
              .textTheme
              .headlineSmall
              ?.copyWith(fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 8),
        Text(
          'اسأل عن التفسير، أو اطلب خطة حفظ، أو استفسر عن معاني الآيات.',
          textAlign: TextAlign.center,
          style: Theme.of(context)
              .textTheme
              .bodyMedium
              ?.copyWith(color: scheme.onSurfaceVariant),
        ),
        const SizedBox(height: 28),
        for (final prompt in _prompts)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Material(
              color: scheme.surfaceContainerHighest.withValues(alpha: 0.6),
              borderRadius: BorderRadius.circular(16),
              child: InkWell(
                borderRadius: BorderRadius.circular(16),
                onTap: () => onPick(prompt),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 14,
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.chat_bubble_outline,
                          size: 18, color: scheme.primary),
                      const SizedBox(width: 12),
                      Expanded(child: Text(prompt)),
                      Icon(Icons.chevron_left,
                          size: 18, color: scheme.onSurfaceVariant),
                    ],
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _ChatBubble extends StatelessWidget {
  const _ChatBubble({required this.message});

  final ChatMessage message;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final isUser = message.role == 'user';
    return Align(
      alignment: isUser ? Alignment.centerLeft : Alignment.centerRight,
      child: Container(
        constraints: BoxConstraints(
          maxWidth: MediaQuery.sizeOf(context).width * 0.86,
        ),
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.fromLTRB(14, 10, 14, 8),
        decoration: BoxDecoration(
          color: isUser
              ? scheme.primary
              : scheme.surfaceContainerHighest.withValues(alpha: 0.7),
          borderRadius: BorderRadius.only(
            topLeft: const Radius.circular(18),
            topRight: const Radius.circular(18),
            bottomLeft: Radius.circular(isUser ? 18 : 4),
            bottomRight: Radius.circular(isUser ? 4 : 18),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SelectableText(
              message.content,
              style: TextStyle(
                color: isUser ? scheme.onPrimary : scheme.onSurface,
                height: 1.7,
                fontSize: 15,
              ),
            ),
            if (!isUser) ...[
              const SizedBox(height: 4),
              Align(
                alignment: Alignment.centerLeft,
                child: InkWell(
                  borderRadius: BorderRadius.circular(8),
                  onTap: () async {
                    await Clipboard.setData(
                      ClipboardData(text: message.content),
                    );
                    if (context.mounted) {
                      showAppSnack(context, 'تم نسخ الرد');
                    }
                  },
                  child: Padding(
                    padding: const EdgeInsets.all(4),
                    child: Icon(
                      Icons.copy_rounded,
                      size: 16,
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _TypingBubble extends StatelessWidget {
  const _TypingBubble();

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Align(
      alignment: Alignment.centerRight,
      child: Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
        decoration: BoxDecoration(
          color: scheme.surfaceContainerHighest.withValues(alpha: 0.7),
          borderRadius: BorderRadius.circular(18),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(
              width: 16,
              height: 16,
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
            const SizedBox(width: 10),
            Text(
              'يكتب…',
              style: TextStyle(color: scheme.onSurfaceVariant),
            ),
          ],
        ),
      ),
    );
  }
}

class _ErrorBar extends StatelessWidget {
  const _ErrorBar({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 0, 16, 8),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: scheme.errorContainer,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          Icon(Icons.error_outline, color: scheme.onErrorContainer),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              message,
              style: TextStyle(color: scheme.onErrorContainer, fontSize: 13),
            ),
          ),
          TextButton(onPressed: onRetry, child: const Text('إعادة')),
        ],
      ),
    );
  }
}

class _Composer extends StatelessWidget {
  const _Composer({
    required this.controller,
    required this.sending,
    required this.onSend,
  });

  final TextEditingController controller;
  final bool sending;
  final ValueChanged<String> onSend;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Material(
      color: scheme.surface,
      elevation: 8,
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: TextField(
                  controller: controller,
                  minLines: 1,
                  maxLines: 5,
                  textInputAction: TextInputAction.newline,
                  decoration: InputDecoration(
                    hintText: 'اكتب سؤالك…',
                    filled: true,
                    fillColor:
                        scheme.surfaceContainerHighest.withValues(alpha: 0.5),
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 12,
                    ),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(24),
                      borderSide: BorderSide.none,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              IconButton.filled(
                tooltip: 'إرسال',
                onPressed: sending ? null : () => onSend(controller.text),
                icon: sending
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Icon(Icons.send_rounded),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
