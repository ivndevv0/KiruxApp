import 'package:flutter/material.dart';
import '../../models/chat/conversation_model.dart';
import '../../services/api/chat_api.dart';
import '../../services/auth/auth_service.dart';
import '../common/adaptive_icon.dart';

String kiruxSharedContent(String postId, {bool isClip = false}) {
  if (!RegExp(r'^[a-zA-Z0-9_-]{1,128}$').hasMatch(postId)) {
    throw ArgumentError('Identificador de publicación no válido');
  }
  return '[KIRUX_${isClip ? 'CLIP' : 'POST'}:$postId]';
}

Future<void> showSendToKiruxSheet(BuildContext context,
    {required String postId, bool isClip = false, String? preview}) async {
  final content = kiruxSharedContent(postId, isClip: isClip);
  final userId = await AuthService.getCurrentUserId();
  if (!context.mounted) return;
  if (userId == null || userId.isEmpty) {
    ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Inicia sesión para enviar mensajes.')));
    return;
  }
  await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => _SendSheet(userId: userId, content: content));
}

class _SendSheet extends StatefulWidget {
  final String userId, content;
  const _SendSheet({required this.userId, required this.content});
  @override
  State<_SendSheet> createState() => _SendSheetState();
}

class _SendSheetState extends State<_SendSheet> {
  List<ConversationModel> _conversations = [];
  String? _error, _sending;
  String _query = '';
  bool _loading = true;
  final _sent = <String>{};
  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final list = await ChatApi.getConversations(widget.userId);
      if (mounted) setState(() => _conversations = list);
    } catch (_) {
      if (mounted) {
        setState(() => _error = 'No se pudieron cargar tus conversaciones.');
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _send(ConversationModel conversation) async {
    if (_sending != null || _sent.contains(conversation.id)) return;
    setState(() {
      _sending = conversation.id;
      _error = null;
    });
    try {
      await ChatApi.sendMessage(conversation.id, widget.content);
      if (mounted) setState(() => _sent.add(conversation.id));
    } catch (error) {
      if (mounted) {
        setState(() => _error =
            'No se pudo enviar. ${error.toString().replaceFirst('Exception: ', '')}');
      }
    } finally {
      if (mounted) setState(() => _sending = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final list = _conversations
        .where((c) => (c.groupName ?? c.otherUsername)
            .toLowerCase()
            .contains(_query.toLowerCase()))
        .toList();
    return PopScope(
        canPop: _sending == null,
        child: SizedBox(
            height: MediaQuery.sizeOf(context).height * .75,
            child: Padding(
                padding: EdgeInsets.fromLTRB(
                    16, 12, 16, MediaQuery.viewInsetsOf(context).bottom),
                child: Column(children: [
                  Row(children: [
                    const Expanded(
                        child: Text('Enviar por Mensajes de Kirux',
                            style: TextStyle(
                                fontSize: 19, fontWeight: FontWeight.w700))),
                    IconButton(
                        onPressed: _sending == null
                            ? () => Navigator.pop(context)
                            : null,
                        icon: const AdaptiveIcon(Icons.close),
                        tooltip: 'Cerrar')
                  ]),
                  TextField(
                      onChanged: (value) => setState(() => _query = value),
                      decoration: const InputDecoration(
                          labelText: 'Buscar conversación',
                          prefixIcon: AdaptiveIcon(Icons.search))),
                  if (_loading) const LinearProgressIndicator(),
                  if (_error != null)
                    Padding(
                        padding: const EdgeInsets.all(12),
                        child: Text(_error!,
                            style: TextStyle(
                                color: Theme.of(context).colorScheme.error))),
                  if (_error != null && _conversations.isEmpty && !_loading)
                    TextButton(
                        onPressed: _load, child: const Text('Reintentar')),
                  Expanded(
                      child: ListView(children: [
                    if (!_loading && _error == null && list.isEmpty)
                      const Padding(
                          padding: EdgeInsets.all(24),
                          child: Text(
                              'No hay conversaciones. Inicia una en Mensajes y vuelve aquí.')),
                    for (final conversation in list)
                      ListTile(
                          leading: AdaptiveIcon(conversation.isGroup
                              ? Icons.group
                              : Icons.person),
                          title: Text(conversation.groupName ??
                              conversation.otherUsername),
                          trailing: _sending == conversation.id
                              ? const SizedBox(
                                  width: 20,
                                  height: 20,
                                  child:
                                      CircularProgressIndicator(strokeWidth: 2))
                              : _sent.contains(conversation.id)
                                  ? const Text('Enviado')
                                  : const AdaptiveIcon(Icons.send),
                          enabled: _sending == null &&
                              !_sent.contains(conversation.id),
                          onTap: () => _send(conversation)),
                  ])),
                ]))));
  }
}
