import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:kirux/src/widgets/common/adaptive_icon.dart';

import '../../models/suggestion_model.dart';
import '../../services/api/suggestions_api.dart';
import '../../theme/app_theme.dart';
import '../../utils/url_helper.dart';

class SuggestionsScreen extends StatefulWidget {
  const SuggestionsScreen({super.key});

  @override
  State<SuggestionsScreen> createState() => _SuggestionsScreenState();
}

class _SuggestionsScreenState extends State<SuggestionsScreen> {
  final ScrollController _scrollController = ScrollController();
  final Set<String> _pendingVotes = <String>{};
  List<SuggestionModel> _suggestions = const [];
  bool _loading = true;
  bool _loadingMore = false;
  bool _hasMore = true;
  String? _error;
  String? _viewerId;
  String _sort = 'top';
  int _offset = 0;
  int _requestGeneration = 0;
  static const int _pageSize = 20;

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
    _initialize();
  }

  Future<void> _initialize() async {
    _viewerId = await SuggestionsApi.currentUserId;
    if (!mounted) return;
    setState(() {});
    await _load(refresh: true);
  }

  @override
  void dispose() {
    _scrollController
      ..removeListener(_onScroll)
      ..dispose();
    super.dispose();
  }

  void _onScroll() {
    if (!_scrollController.hasClients ||
        _loading ||
        _loadingMore ||
        !_hasMore) {
      return;
    }
    if (_scrollController.position.extentAfter < 420) {
      _loadMore();
    }
  }

  Future<void> _load({required bool refresh, bool silent = false}) async {
    if (!refresh && (_loading || _loadingMore || !_hasMore)) return;
    final generation = refresh ? ++_requestGeneration : _requestGeneration;
    if (refresh) {
      _offset = 0;
      _hasMore = true;
      if (mounted) {
        setState(() {
          _loading = !silent;
          _loadingMore = false;
        });
      }
    } else {
      if (mounted) setState(() => _loadingMore = true);
    }

    try {
      final page = await SuggestionsApi.list(
        sort: _sort,
        offset: refresh ? 0 : _offset,
        limit: _pageSize,
      );
      if (!mounted || generation != _requestGeneration) return;
      setState(() {
        if (refresh) {
          _suggestions = page.suggestions;
        } else {
          final existing = _suggestions.map((item) => item.id).toSet();
          _suggestions = [
            ..._suggestions,
            ...page.suggestions.where((item) => existing.add(item.id)),
          ];
        }
        _offset = _suggestions.length;
        _hasMore = page.hasMore;
        _error = null;
      });
    } catch (error) {
      if (!mounted || generation != _requestGeneration) return;
      if (refresh || _suggestions.isEmpty) {
        setState(() => _error = _message(error));
      } else {
        _showMessage(_message(error));
      }
    } finally {
      if (mounted && generation == _requestGeneration) {
        setState(() {
          _loading = false;
          _loadingMore = false;
        });
      }
    }
  }

  Future<void> _loadMore() => _load(refresh: false, silent: true);

  Future<void> _changeSort(String sort) async {
    if (sort == _sort) return;
    setState(() => _sort = sort);
    await _load(refresh: true);
  }

  Future<void> _toggleVote(SuggestionModel suggestion) async {
    if (suggestion.creatorId == _viewerId) {
      _showMessage('No puedes votar tu propia sugerencia.');
      return;
    }
    if (_pendingVotes.contains(suggestion.id)) return;
    setState(() => _pendingVotes.add(suggestion.id));
    try {
      await SuggestionsApi.setVote(suggestion.id, voted: suggestion.hasVoted);
      await _load(refresh: true, silent: true);
    } catch (error) {
      if (mounted) _showMessage(_message(error));
    } finally {
      if (mounted) setState(() => _pendingVotes.remove(suggestion.id));
    }
  }

  Future<void> _showCreateSheet() async {
    final titleController = TextEditingController();
    final descriptionController = TextEditingController();
    final created = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) {
        final colors = AppColors.of(sheetContext);
        var posting = false;
        String? error;
        return StatefulBuilder(
          builder: (context, setSheetState) => AnimatedPadding(
            duration: const Duration(milliseconds: 180),
            padding: EdgeInsets.only(
                bottom: MediaQuery.viewInsetsOf(context).bottom),
            child: Container(
              decoration: BoxDecoration(
                color: colors.cardElevated,
                borderRadius:
                    const BorderRadius.vertical(top: Radius.circular(28)),
                border: Border.all(color: colors.border),
              ),
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(22, 14, 22, 24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Center(
                      child: Container(
                        width: 42,
                        height: 4,
                        decoration: BoxDecoration(
                          color: colors.subtext.withValues(alpha: 0.45),
                          borderRadius: BorderRadius.circular(4),
                        ),
                      ),
                    ),
                    const SizedBox(height: 22),
                    Text('Propón una idea',
                        style: TextStyle(
                            color: colors.text,
                            fontSize: 23,
                            fontWeight: FontWeight.w800)),
                    const SizedBox(height: 6),
                    Text(
                        'La comunidad podrá apoyarla con votos. Tú también puedes votar por otras ideas.',
                        style: TextStyle(color: colors.subtext, height: 1.4)),
                    const SizedBox(height: 20),
                    TextField(
                      controller: titleController,
                      maxLength: 100,
                      textCapitalization: TextCapitalization.sentences,
                      decoration: _fieldDecoration(
                        colors,
                        label: 'Título',
                        hint: '¿Qué te gustaría añadir?',
                      ),
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      controller: descriptionController,
                      maxLength: 1200,
                      minLines: 3,
                      maxLines: 6,
                      textCapitalization: TextCapitalization.sentences,
                      decoration: _fieldDecoration(
                        colors,
                        label: 'Descripción',
                        hint: 'Cuéntanos un poco más (opcional)',
                      ),
                    ),
                    if (error != null) ...[
                      const SizedBox(height: 4),
                      Text(error!,
                          style: TextStyle(color: colors.error, fontSize: 13)),
                    ],
                    const SizedBox(height: 12),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton.icon(
                        onPressed: posting
                            ? null
                            : () async {
                                final title = titleController.text.trim();
                                if (title.isEmpty) {
                                  setSheetState(() => error =
                                      'Escribe un título para tu sugerencia.');
                                  return;
                                }
                                setSheetState(() {
                                  posting = true;
                                  error = null;
                                });
                                try {
                                  await SuggestionsApi.create(
                                    title: title,
                                    description:
                                        descriptionController.text.trim(),
                                  );
                                  if (sheetContext.mounted) {
                                    Navigator.of(sheetContext).pop(true);
                                  }
                                } catch (exception) {
                                  setSheetState(() {
                                    posting = false;
                                    error = _message(exception);
                                  });
                                }
                              },
                        icon: posting
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child:
                                    CircularProgressIndicator(strokeWidth: 2))
                            : const AdaptiveIcon(Icons.send_rounded),
                        label: Text(posting ? 'Publicando…' : 'Publicar idea'),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
    titleController.dispose();
    descriptionController.dispose();
    if (created == true && mounted) {
      setState(() => _sort = 'recent');
      await _load(refresh: true);
      _showMessage('Sugerencia publicada.');
    }
  }

  InputDecoration _fieldDecoration(AppColors colors,
      {required String label, required String hint}) {
    return InputDecoration(
      labelText: label,
      hintText: hint,
      filled: true,
      fillColor: colors.inputBg,
      counterStyle: TextStyle(color: colors.subtext),
      labelStyle: TextStyle(color: colors.subtext),
      hintStyle: TextStyle(color: colors.subtext.withValues(alpha: 0.75)),
      border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(color: colors.border)),
      enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(color: colors.border)),
      focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(color: colors.primary, width: 1.5)),
    );
  }

  String _message(Object error) =>
      error.toString().replaceFirst(RegExp(r'^Exception: '), '');

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        content: Text(message),
        behavior: SnackBarBehavior.floating,
      ));
  }

  String _timeLabel(DateTime date) {
    final age = DateTime.now().difference(date);
    if (age.inMinutes < 1) return 'ahora';
    if (age.inHours < 1) return 'hace ${age.inMinutes} min';
    if (age.inDays < 1) return 'hace ${age.inHours} h';
    if (age.inDays < 7) return 'hace ${age.inDays} d';
    return '${date.day}/${date.month}/${date.year}';
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return Scaffold(
      backgroundColor: colors.bg,
      appBar: AppBar(
        backgroundColor: colors.surface,
        foregroundColor: colors.text,
        elevation: 0,
        title: const Text('Sugerencias',
            style: TextStyle(fontWeight: FontWeight.w800)),
        actions: [
          IconButton(
            tooltip: 'Actualizar',
            onPressed: _loading ? null : () => _load(refresh: true),
            icon: const AdaptiveIcon(Icons.refresh_rounded),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _showCreateSheet,
        icon: const AdaptiveIcon(Icons.add_rounded),
        label: const Text('Proponer idea'),
      ),
      body: _loading && _suggestions.isEmpty
          ? Center(
              child: CircularProgressIndicator(color: colors.primary),
            )
          : _error != null && _suggestions.isEmpty
              ? _buildError(colors)
              : RefreshIndicator(
                  color: colors.primary,
                  onRefresh: () => _load(refresh: true),
                  child: ListView.builder(
                    controller: _scrollController,
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.fromLTRB(16, 14, 16, 100),
                    itemCount: 1 +
                        (_suggestions.isEmpty ? 1 : _suggestions.length) +
                        (_loadingMore ? 1 : 0),
                    itemBuilder: (context, index) {
                      if (index == 0) return _buildIntro(colors);
                      if (_suggestions.isEmpty && index == 1) {
                        return _buildEmpty(colors);
                      }
                      final suggestionIndex = index - 1;
                      if (suggestionIndex >= _suggestions.length) {
                        return Padding(
                          padding: const EdgeInsets.all(18),
                          child: Center(
                              child: CircularProgressIndicator(
                                  color: colors.primary)),
                        );
                      }
                      return _buildSuggestionCard(
                          colors, _suggestions[suggestionIndex]);
                    },
                  ),
                ),
    );
  }

  Widget _buildError(AppColors colors) => Center(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              AdaptiveIcon(Icons.cloud_off_rounded, size: 42, color: colors.subtext),
              const SizedBox(height: 12),
              Text(_error ?? 'No se pudieron cargar las sugerencias.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: colors.text)),
              const SizedBox(height: 14),
              OutlinedButton.icon(
                onPressed: () => _load(refresh: true),
                icon: const AdaptiveIcon(Icons.refresh_rounded),
                label: const Text('Reintentar'),
              ),
            ],
          ),
        ),
      );

  Widget _buildEmpty(AppColors colors) => Padding(
        padding: const EdgeInsets.fromLTRB(24, 34, 24, 20),
        child: Column(
          children: [
            Container(
              width: 70,
              height: 70,
              decoration: BoxDecoration(
                color: colors.primary.withValues(alpha: 0.12),
                shape: BoxShape.circle,
              ),
              child: AdaptiveIcon(Icons.lightbulb_outline_rounded,
                  color: colors.primary, size: 34),
            ),
            const SizedBox(height: 14),
            Text('Aún no hay sugerencias',
                style: TextStyle(
                    color: colors.text,
                    fontSize: 18,
                    fontWeight: FontWeight.w800)),
            const SizedBox(height: 6),
            Text('Publica la primera idea y deja que la comunidad la vote.',
                textAlign: TextAlign.center,
                style: TextStyle(color: colors.subtext, height: 1.4)),
          ],
        ),
      );

  Widget _buildIntro(AppColors colors) => Container(
        margin: const EdgeInsets.only(bottom: 16),
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: [
              colors.primary.withValues(alpha: 0.2),
              colors.cardElevated,
            ],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: colors.primary.withValues(alpha: 0.35)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: colors.primary.withValues(alpha: 0.18),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: AdaptiveIcon(Icons.lightbulb_rounded,
                    color: colors.primary, size: 25),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text('Ideas que mejoran Kirux',
                    style: TextStyle(
                        color: colors.text,
                        fontWeight: FontWeight.w800,
                        fontSize: 17)),
              ),
            ]),
            const SizedBox(height: 11),
            Text(
                'Publica una propuesta y apoya con tu voto las que te gustaría ver. No puedes votar tu propia idea.',
                style: TextStyle(color: colors.subtext, height: 1.4)),
            const SizedBox(height: 15),
            Wrap(
              spacing: 8,
              children: [
                _sortChip(colors, 'top', 'Más votadas', Icons.trending_up),
                _sortChip(colors, 'recent', 'Recientes', Icons.schedule),
              ],
            ),
          ],
        ),
      );

  Widget _sortChip(
      AppColors colors, String value, String label, IconData icon) {
    final selected = _sort == value;
    return ChoiceChip(
      selected: selected,
      showCheckmark: false,
      onSelected: (_) => _changeSort(value),
      avatar: AdaptiveIcon(icon,
          size: 17, color: selected ? colors.onPrimary : colors.subtext),
      label: Text(label),
      labelStyle: TextStyle(
          color: selected ? colors.onPrimary : colors.subtext,
          fontWeight: FontWeight.w700),
      selectedColor: colors.primary,
      backgroundColor: colors.card,
      side: BorderSide(color: selected ? colors.primary : colors.border),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
    );
  }

  Widget _buildSuggestionCard(AppColors colors, SuggestionModel suggestion) {
    final isOwn = suggestion.creatorId == _viewerId;
    final pending = _pendingVotes.contains(suggestion.id);
    final avatarUrl = suggestion.creatorAvatarUrl == null
        ? null
        : UrlHelper.fixMediaUrl(suggestion.creatorAvatarUrl);
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: colors.card,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: colors.border.withValues(alpha: 0.8)),
        boxShadow: colors.cardShadow,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            ClipOval(
              child: avatarUrl == null || avatarUrl.isEmpty
                  ? Container(
                      width: 42,
                      height: 42,
                      color: colors.chipBg,
                      child: AdaptiveIcon(Icons.person_rounded,
                          color: colors.subtext, size: 23),
                    )
                  : CachedNetworkImage(
                      imageUrl: avatarUrl,
                      width: 42,
                      height: 42,
                      fit: BoxFit.cover,
                      errorWidget: (_, __, ___) => Container(
                        color: colors.chipBg,
                        child: AdaptiveIcon(Icons.person_rounded,
                            color: colors.subtext, size: 23),
                      ),
                    ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('@${suggestion.creatorUsername}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                          color: colors.text, fontWeight: FontWeight.w700)),
                  Text(_timeLabel(suggestion.createdAt),
                      style: TextStyle(color: colors.subtext, fontSize: 12)),
                ],
              ),
            ),
            if (isOwn)
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: colors.primary.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(18),
                ),
                child: Text('Tu idea',
                    style: TextStyle(
                        color: colors.primary,
                        fontSize: 12,
                        fontWeight: FontWeight.w800)),
              ),
          ]),
          const SizedBox(height: 14),
          Text(suggestion.title,
              style: TextStyle(
                  color: colors.text,
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  height: 1.25)),
          if (suggestion.description.trim().isNotEmpty) ...[
            const SizedBox(height: 7),
            Text(suggestion.description,
                style: TextStyle(color: colors.subtext, height: 1.45)),
          ],
          const SizedBox(height: 14),
          Row(children: [
            Tooltip(
              message: isOwn
                  ? 'No puedes votar tu propia sugerencia'
                  : suggestion.hasVoted
                      ? 'Quitar tu voto'
                      : 'Apoyar esta sugerencia',
              child: FilledButton.tonalIcon(
                onPressed:
                    isOwn || pending ? null : () => _toggleVote(suggestion),
                icon: pending
                    ? SizedBox(
                        width: 17,
                        height: 17,
                        child: CircularProgressIndicator(
                            strokeWidth: 2, color: colors.primary),
                      )
                    : AdaptiveIcon(suggestion.hasVoted
                        ? Icons.thumb_up_rounded
                        : Icons.thumb_up_outlined),
                label: Text(isOwn
                    ? '${suggestion.voteCount} votos'
                    : suggestion.hasVoted
                        ? 'Votaste · ${suggestion.voteCount}'
                        : 'Votar · ${suggestion.voteCount}'),
                style: FilledButton.styleFrom(
                  foregroundColor: suggestion.hasVoted || isOwn
                      ? colors.primary
                      : colors.text,
                  backgroundColor: suggestion.hasVoted
                      ? colors.primary.withValues(alpha: 0.16)
                      : colors.chipBg,
                  disabledForegroundColor: colors.primary,
                ),
              ),
            ),
            const Spacer(),
            AdaptiveIcon(Icons.how_to_vote_outlined, size: 17, color: colors.subtext),
            const SizedBox(width: 5),
            Text('Vota por tus favoritas',
                style: TextStyle(color: colors.subtext, fontSize: 12)),
          ]),
        ],
      ),
    );
  }
}
