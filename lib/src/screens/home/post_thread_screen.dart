import 'package:flutter/material.dart';
import 'package:kirux/src/widgets/common/adaptive_icon.dart';

import '../../models/post/post_model.dart';
import '../../models/user/user_model.dart';
import '../../services/api/api_service.dart';
import '../../theme/app_theme.dart';
import '../../widgets/post/post_card.dart';

class PostThreadScreen extends StatefulWidget {
  const PostThreadScreen({
    super.key,
    required this.postId,
    this.currentUser,
  });

  final String postId;
  final UserModel? currentUser;

  @override
  State<PostThreadScreen> createState() => _PostThreadScreenState();
}

class _PostThreadScreenState extends State<PostThreadScreen> {
  PostModel? _original;
  List<PostModel> _responses = const [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    if (mounted) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }
    try {
      final values = await Future.wait<dynamic>([
        ApiService.getPostById(widget.postId),
        ApiService.getPostResponses(widget.postId),
      ]);
      if (!mounted) return;
      setState(() {
        _original = values[0] as PostModel;
        _responses = values[1] as List<PostModel>;
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error.toString().replaceFirst('Exception: ', '');
        _loading = false;
      });
    }
  }

  PostModel? _findPost(String id) {
    if (_original?.id == id) return _original;
    final index = _responses.indexWhere((item) => item.id == id);
    return index < 0 ? null : _responses[index];
  }

  Future<void> _toggleLike(PostModel post) async {
    final original = _findPost(post.id);
    if (original == null) return;
    final desired = !original.userHasLiked;
    PostModel withState(PostModel current, bool liked) {
      if (current.userHasLiked == liked) return current;
      return current.copyWith(
        userHasLiked: liked,
        likeCount:
            (current.likeCount + (liked ? 1 : -1)).clamp(0, 0x7fffffff).toInt(),
      );
    }

    void update(PostModel value) {
      if (_original?.id == value.id) {
        _original = value;
      }
      final index = _responses.indexWhere((item) => item.id == value.id);
      if (index >= 0) _responses[index] = value;
    }

    setState(() => update(withState(original, desired)));
    try {
      final serverLiked = await ApiService.toggleLike(post.id);
      if (mounted)
        setState(() {
          final current = _findPost(post.id);
          if (current != null) update(withState(current, serverLiked));
        });
    } catch (error) {
      if (!mounted) return;
      setState(() => update(original));
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text('No se pudo actualizar el me gusta: $error'),
        backgroundColor: AppTheme.errorColor,
        behavior: SnackBarBehavior.floating,
      ));
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return Scaffold(
      backgroundColor: colors.bg,
      appBar: AppBar(
        title: const Text('Publicación y respuestas'),
        backgroundColor: colors.bg,
        foregroundColor: colors.text,
      ),
      body: _loading && _original == null
          ? Center(child: CircularProgressIndicator(color: colors.primary))
          : _error != null && _original == null
              ? _errorView(colors)
              : RefreshIndicator(
                  onRefresh: _load,
                  color: colors.primary,
                  child: ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.only(top: 10, bottom: 28),
                    children: [
                      if (_original != null)
                        PostCard(
                          key: ValueKey('thread_original_${_original!.id}'),
                          post: _original!,
                          currentUser: widget.currentUser,
                          onLikeToggled: () => _toggleLike(_original!),
                        ),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(20, 18, 20, 8),
                        child: Row(children: [
                          AdaptiveIcon(Icons.forum_outlined,
                              color: colors.primary, size: 18),
                          const SizedBox(width: 8),
                          Text('Respuestas',
                              style: TextStyle(
                                  color: colors.text,
                                  fontSize: 17,
                                  fontWeight: FontWeight.w800)),
                          const Spacer(),
                          Text('${_responses.length}',
                              style: TextStyle(
                                  color: colors.subtext,
                                  fontWeight: FontWeight.w700)),
                        ]),
                      ),
                      if (_responses.isEmpty)
                        Padding(
                          padding: const EdgeInsets.fromLTRB(24, 32, 24, 42),
                          child: Column(children: [
                            AdaptiveIcon(Icons.chat_bubble_outline_rounded,
                                color: colors.subtext, size: 34),
                            const SizedBox(height: 10),
                            Text('Aún no hay respuestas',
                                style: TextStyle(
                                    color: colors.text,
                                    fontWeight: FontWeight.w700)),
                          ]),
                        )
                      else
                        for (final response in _responses)
                          PostCard(
                            key: ValueKey('thread_response_${response.id}'),
                            post: response,
                            currentUser: widget.currentUser,
                            onLikeToggled: () => _toggleLike(response),
                          ),
                    ],
                  ),
                ),
    );
  }

  Widget _errorView(AppColors colors) => Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            AdaptiveIcon(Icons.cloud_off_rounded, color: colors.subtext, size: 38),
            const SizedBox(height: 12),
            Text(_error ?? 'No se pudo cargar la publicación.',
                textAlign: TextAlign.center,
                style: TextStyle(color: colors.text)),
            const SizedBox(height: 12),
            FilledButton.icon(
              onPressed: _load,
              icon: const AdaptiveIcon(Icons.refresh_rounded),
              label: const Text('Reintentar'),
            ),
          ]),
        ),
      );
}
