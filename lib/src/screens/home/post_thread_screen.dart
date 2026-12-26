import 'package:flutter/material.dart';
import 'package:kirux/src/widgets/common/adaptive_icon.dart';

import '../../models/post/post_model.dart';
import '../../models/user/user_model.dart';
import '../../services/api/api_service.dart';
import '../../services/system/visible_refresh.dart';
import '../../widgets/post/comments_sheet.dart';
import '../../theme/app_theme.dart';
import '../../widgets/post/post_card.dart';

class PostThreadScreen extends StatefulWidget {
  const PostThreadScreen({
    super.key,
    required this.postId,
    this.initialPost,
    this.currentUser,
  });

  final String postId;
  final PostModel? initialPost;
  final UserModel? currentUser;

  @override
  State<PostThreadScreen> createState() => _PostThreadScreenState();
}

class _PostThreadScreenState extends State<PostThreadScreen>
    with VisibleRefresh<PostThreadScreen> {
  PostModel? _original;
  List<PostModel> _responses = const [];
  bool _loading = true;
  bool _isFetching = false;
  final _replyFocus = FocusNode();
  String? _error;

  @override
  void initState() {
    super.initState();
    _original = widget.initialPost;
    _load();
  }

  @override
  void dispose() {
    _replyFocus.dispose();
    super.dispose();
  }

  @override
  Future<void> refreshVisibleContent() => _load(silent: true);

  Future<void> _load({bool silent = false}) async {
    if (_isFetching) return;
    _isFetching = true;
    if (!silent) {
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
        _error = null;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        if (!silent || _original == null)
          _error = error.toString().replaceFirst('Exception: ', '');
        _loading = false;
      });
    } finally {
      _isFetching = false;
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
        title: const Text('Publicación'),
        centerTitle: true,
        backgroundColor: colors.bg,
        foregroundColor: colors.text,
      ),
      body: _original == null
          ? _loading
              ? Center(child: CircularProgressIndicator(color: colors.primary))
              : _errorView(colors)
          : SafeArea(
              top: false,
              child: CommentsSheet(
                postId: widget.postId,
                postAuthorId: _original!.userId,
                currentUser: widget.currentUser,
                composerFocusNode: _replyFocus,
                onCommentCountChanged: (count) {
                  final original = _original;
                  if (mounted &&
                      original != null &&
                      count != original.commentCount) {
                    setState(() =>
                        _original = original.copyWith(commentCount: count));
                  }
                },
                leadingContent: Column(
                  children: [
                    PostCard(
                      post: _original!,
                      fullWidth: true,
                      currentUser: widget.currentUser,
                      onLikeToggled: () => _toggleLike(_original!),
                      onCommentRequested: _replyFocus.requestFocus,
                    ),
                    if (_responses.isNotEmpty) ...[
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                        child: Align(
                          alignment: AlignmentDirectional.centerStart,
                          child: Text('Respuestas en publicaciones',
                              style: Theme.of(context).textTheme.titleMedium),
                        ),
                      ),
                      for (final response in _responses)
                        PostCard(
                          key: ValueKey(response.id),
                          post: response,
                          currentUser: widget.currentUser,
                          onLikeToggled: () => _toggleLike(response),
                        ),
                    ],
                    const Divider(height: 1),
                  ],
                ),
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
