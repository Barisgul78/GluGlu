import 'package:flutter/material.dart';
import 'package:flutter_ai_toolkit/flutter_ai_toolkit.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../../core/constants/app_sizes.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/snackbars.dart';
import '../../data/models/ai_chat_message.dart';
import '../../data/services/ai_chat_service.dart';

class AiChatScreen extends StatefulWidget {
  // Anasayfadaki çipten gelirse sohbet açılır açılmaz ilk mesaj olarak gönderilir
  final String? initialPrompt;

  const AiChatScreen({super.key, this.initialPrompt});

  @override
  State<AiChatScreen> createState() => _AiChatScreenState();
}

class _AiChatScreenState extends State<AiChatScreen> {
  FirebaseProvider? _provider;
  bool _loading = true;
  bool _sendingInitial = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _provider?.removeListener(_onHistoryChanged);
    _provider?.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final saved = await AiChatService.loadHistory();
      if (!mounted) return;
      final provider = FirebaseProvider(
        model: AiChatService.createModel(),
        history: [
          for (final m in saved)
            ChatMessage(
              origin: m.role == AiChatRole.kullanici
                  ? MessageOrigin.user
                  : MessageOrigin.llm,
              text: m.text,
              attachments: const [],
            ),
        ],
      );
      provider.addListener(_onHistoryChanged);
      setState(() {
        _provider = provider;
        _loading = false;
      });
      final prompt = widget.initialPrompt;
      if (prompt != null && prompt.trim().isNotEmpty) {
        await _sendInitial(provider, prompt.trim());
      }
    } catch (e) {
      debugPrint('Sohbet yüklenemedi: $e');
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = 'Sohbet yüklenemedi. İnternet bağlantını kontrol edip tekrar dene.';
      });
    }
  }

  // LlmChatView kendi gönderimini yönetir; çipten gelen ilk mesaj için akışı biz tüketiriz.
  Future<void> _sendInitial(FirebaseProvider provider, String prompt) async {
    setState(() => _sendingInitial = true);
    try {
      await provider.sendMessageStream(prompt).drain<void>();
    } catch (e) {
      debugPrint('İlk mesaj gönderilemedi: $e');
      if (mounted) {
        showErrorSnackBar(
            context, 'Mesaj gönderilemedi. Lütfen tekrar dene.');
      }
    } finally {
      if (mounted) setState(() => _sendingInitial = false);
    }
  }

  // Provider yalnızca yanıt tamamlanınca veya geçmiş değişince bildirir.
  Future<void> _onHistoryChanged() async {
    final provider = _provider;
    if (provider == null) return;
    final stored = _toStored(provider.history);
    try {
      if (stored.isEmpty) {
        await AiChatService.clearHistory();
      } else {
        await AiChatService.saveHistory(stored);
      }
    } catch (e) {
      debugPrint('Sohbet kaydedilemedi: $e');
      if (mounted) {
        showErrorSnackBar(context, 'Sohbet kaydedilemedi.');
      }
    }
  }

  // Yanıtı gelmemiş kullanıcı mesajı ve boş yanıtlar atlanır; böylece geçmiş
  // her zaman kullanıcı/asistan çiftlerinden oluşur (Gemini ardışık aynı rolü reddedebilir).
  List<AiChatMessage> _toStored(Iterable<ChatMessage> history) {
    final list = history.toList();
    final result = <AiChatMessage>[];
    for (var i = 0; i + 1 < list.length; i++) {
      final user = list[i];
      final reply = list[i + 1];
      final replyText = reply.text?.trim() ?? '';
      if (user.origin.isUser && reply.origin.isLlm && replyText.isNotEmpty) {
        final now = DateTime.now();
        result.add(AiChatMessage(
            role: AiChatRole.kullanici, text: user.text ?? '', date: now));
        result.add(AiChatMessage(
            role: AiChatRole.asistan, text: replyText, date: now));
        i++;
      }
    }
    return result;
  }

  Future<void> _confirmClear() async {
    final provider = _provider;
    if (provider == null || provider.history.isEmpty) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: kBackground,
        title: Text('Sohbet temizlensin mi?',
            style: GoogleFonts.manrope(
                color: kOnSurface, fontWeight: FontWeight.w700)),
        content: Text('Tüm mesajlar kalıcı olarak silinir.',
            style: GoogleFonts.manrope(
                color: kOnSurfaceVariant, fontWeight: FontWeight.w500)),
        actions: [
          TextButton(
            onPressed: () => ctx.pop(false),
            child: Text('Vazgeç',
                style: GoogleFonts.manrope(
                    color: kOnSurfaceVariant, fontWeight: FontWeight.w700)),
          ),
          TextButton(
            onPressed: () => ctx.pop(true),
            child: Text('Temizle',
                style: GoogleFonts.manrope(
                    color: kError, fontWeight: FontWeight.w700)),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    // history setter dinleyiciyi tetikler; boş liste servis tarafında silme olarak yazılır
    provider.history = [];
  }

  LlmChatViewStyle _chatStyle() {
    final body = GoogleFonts.manrope(
      color: kOnSurface,
      fontSize: AppSizes.fontMd,
      fontWeight: FontWeight.w500,
    );
    return LlmChatViewStyle(
      backgroundColor: kBackground,
      progressIndicatorColor: kPrimary,
      userMessageStyle: UserMessageStyle(
        textStyle: body.copyWith(color: kOnPrimary),
        decoration: const BoxDecoration(
          color: kPrimary,
          borderRadius: BorderRadius.all(Radius.circular(AppSizes.radiusLg)),
        ),
      ),
      llmMessageStyle: const LlmMessageStyle(
        icon: Icons.auto_awesome_outlined,
        iconColor: kPrimary,
        iconDecoration: BoxDecoration(
          color: kMapBackground,
          shape: BoxShape.circle,
        ),
        decoration: BoxDecoration(
          color: kMapBackground,
          borderRadius: BorderRadius.all(Radius.circular(AppSizes.radiusLg)),
        ),
      ),
      chatInputStyle: ChatInputStyle(
        textStyle: body,
        hintStyle: body.copyWith(color: kOnSurfaceVariant),
        hintText: 'Mesajını yaz...',
        backgroundColor: kBackground,
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius:
              BorderRadius.all(Radius.circular(AppSizes.radiusFull)),
        ),
      ),
      suggestionStyle: SuggestionStyle(
        textStyle: body.copyWith(fontSize: AppSizes.font13),
        decoration: BoxDecoration(
          color: kPrimaryFixed.withValues(alpha: 0.6),
          borderRadius:
              const BorderRadius.all(Radius.circular(AppSizes.radiusFull)),
        ),
      ),
      submitButtonStyle: const ActionButtonStyle(
        iconColor: kOnPrimary,
        iconDecoration: BoxDecoration(
          color: kPrimary,
          shape: BoxShape.circle,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: kBackground,
      appBar: AppBar(
        backgroundColor: kBackground,
        foregroundColor: kOnSurface,
        elevation: 0,
        scrolledUnderElevation: 0,
        title: Text(
          'GluGu AI',
          style: GoogleFonts.manrope(
            color: kOnSurface,
            fontSize: AppSizes.fontXl,
            fontWeight: FontWeight.w700,
          ),
        ),
        actions: [
          IconButton(
            tooltip: 'Sohbeti temizle',
            icon: const Icon(Icons.delete_outline_rounded),
            onPressed: _provider == null ? null : _confirmClear,
          ),
        ],
      ),
      body: SafeArea(child: _buildBody()),
    );
  }

  Widget _buildBody() {
    if (_loading) {
      return const Center(child: CircularProgressIndicator(color: kPrimary));
    }
    final provider = _provider;
    if (_error != null || provider == null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(AppSizes.lg),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                _error ?? 'Sohbet yüklenemedi.',
                textAlign: TextAlign.center,
                style: GoogleFonts.manrope(
                  color: kOnSurfaceVariant,
                  fontSize: AppSizes.fontMd,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: AppSizes.md),
              TextButton(
                onPressed: _load,
                child: Text('Tekrar dene',
                    style: GoogleFonts.manrope(
                        color: kPrimary, fontWeight: FontWeight.w700)),
              ),
            ],
          ),
        ),
      );
    }
    return Column(
      children: [
        if (_sendingInitial)
          const LinearProgressIndicator(
              color: kPrimary, backgroundColor: kMapBackground),
        Padding(
          padding: const EdgeInsets.symmetric(
              horizontal: AppSizes.md, vertical: AppSizes.sm),
          child: Text(
            'AI yanıtları glutensizlik garantisi vermez.',
            textAlign: TextAlign.center,
            style: GoogleFonts.manrope(
              color: kOnSurfaceVariant,
              fontSize: AppSizes.fontXs + 1,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        Expanded(
          child: LlmChatView(
            provider: provider,
            style: _chatStyle(),
            enableAttachments: false,
            enableVoiceNotes: false,
            welcomeMessage:
                'Merhaba! Glutensiz yaşamla ilgili ne öğrenmek istersin?',
            suggestions: const [
              'Etiket okuma nasıl yapılır?',
              'Dışarıda yemek yerken nelere dikkat etmeliyim?',
            ],
            cancelMessage: 'İptal edildi',
            errorMessage: 'Bir hata oluştu',
            onErrorCallback: (context, error) {
              debugPrint('GluGu AI hatası: ${error.message}');
              showErrorSnackBar(context, 'Yanıt alınamadı. Lütfen tekrar dene.');
            },
          ),
        ),
      ],
    );
  }
}
