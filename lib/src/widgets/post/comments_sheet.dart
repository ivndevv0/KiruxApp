import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:kirux/src/widgets/common/adaptive_icon.dart';
import 'package:provider/provider.dart';
import 'package:cached_network_image/cached_network_image.dart';
import '../../models/post/comment_model.dart';
import '../common/sponsor_role_mark.dart';
import '../../models/user/user_model.dart';
import '../../services/api/api_service.dart';
import '../../services/auth/auth_service.dart';
import '../../theme/app_theme.dart';
import '../../screens/profile/profile_screen.dart';
import '../common/badge_icon.dart';

class CommentsSheet extends StatefulWidget {
  final String postId;
  final String? postAuthorId;
  final UserModel? currentUser;
  final void Function(int totalComments)? onCommentCountChanged;

  const CommentsSheet({
    super.key,
    required this.postId,
    this.postAuthorId,
    this.currentUser,
    this.onCommentCountChanged,
  });

  @override
  State<CommentsSheet> createState() => _CommentsSheetState();
}

class _CommentsSheetState extends State<CommentsSheet> {
  final TextEditingController _controller = TextEditingController();
  final FocusNode _focusNode = FocusNode();
  List<CommentModel> _comments = [];
  bool _isLoading = true;
  bool _isLoadingMoreComments = false;
  bool _hasMoreComments = true;
  String? _commentsBefore;
  String? _commentsBeforeId;
  int _commentsOffset = 0;
  static const int _commentsPageSize = 40;
  bool _isSending = false;
  bool _showStickers = false;
  String? _replyingTo;
  String? _replyingToUsername;

  Timer? _mentionDebounce;
  List<UserModel> _mentionSuggestions = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _mentionDebounce?.cancel();
    _controller.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  void _onTextChanged(String text) {
    final cursorPos = _controller.selection.baseOffset;
    final textBeforeCursor = cursorPos >= 0 && cursorPos <= text.length
        ? text.substring(0, cursorPos)
        : text;

    final atIndex = textBeforeCursor.lastIndexOf('@');
    if (atIndex != -1) {
      final query = textBeforeCursor.substring(atIndex + 1);
      if (!query.contains(' ') && query.isNotEmpty && query.length <= 20) {
        _mentionDebounce?.cancel();
        _mentionDebounce = Timer(const Duration(milliseconds: 300), () async {
          try {
            final results = await ApiService.searchUsers(query);
            if (mounted) {
              setState(() {
                _mentionSuggestions = results.take(6).toList();
              });
            }
          } catch (_) {}
        });
        return;
      }
    }

    if (_mentionSuggestions.isNotEmpty) {
      setState(() => _mentionSuggestions = []);
    }
  }

  void _selectMention(UserModel user) {
    final text = _controller.text;
    final cursorPos = _controller.selection.baseOffset;
    final textBeforeCursor = cursorPos >= 0 && cursorPos <= text.length
        ? text.substring(0, cursorPos)
        : text;
    final textAfterCursor = cursorPos >= 0 && cursorPos <= text.length
        ? text.substring(cursorPos)
        : '';

    final atIndex = textBeforeCursor.lastIndexOf('@');
    if (atIndex != -1) {
      final prefix = textBeforeCursor.substring(0, atIndex);
      final newText = '$prefix@${user.username} $textAfterCursor';
      final newCursorPos = prefix.length + user.username.length + 2;

      _controller.value = TextEditingValue(
        text: newText,
        selection: TextSelection.collapsed(offset: newCursorPos),
      );
    }

    setState(() {
      _mentionSuggestions = [];
    });
  }

  List<CommentModel> _getAllReplies(CommentModel root) {
    final List<CommentModel> list = [];
    final Set<String> seenIds = {};
    void collect(CommentModel parent) {
      if (parent.replies != null) {
        for (final r in parent.replies!) {
          if (!seenIds.contains(r.id)) {
            seenIds.add(r.id);
            list.add(r);
            collect(r);
          }
        }
      }
    }

    collect(root);
    list.sort((a, b) => a.createdAt.compareTo(b.createdAt));
    return list;
  }

  Future<void> _load({bool showSpinner = true, bool loadMore = false}) async {
    if (_isLoadingMoreComments || (loadMore && !_hasMoreComments)) return;
    if (loadMore) {
      setState(() => _isLoadingMoreComments = true);
    } else if (showSpinner) {
      setState(() => _isLoading = true);
    }
    try {
      final page = await ApiService.getCommentPage(
        widget.postId,
        limit: _commentsPageSize,
        offset: loadMore ? _commentsOffset : 0,
        before: loadMore ? _commentsBefore : null,
        beforeId: loadMore ? _commentsBeforeId : null,
      );
      if (mounted) {
        setState(() {
          if (loadMore) {
            final knownIds = <String>{};
            for (final root in _comments) {
              knownIds.add(root.id);
              knownIds.addAll(_getAllReplies(root).map((reply) => reply.id));
            }
            final older = page.comments.where((root) => knownIds.add(root.id));
            if (page.nextOffset != null) {
              _comments.addAll(older);
            } else {
              _comments.insertAll(0, older);
            }
          } else {
            _comments = page.comments;
          }
          _commentsBefore = page.before;
          _commentsBeforeId = page.beforeId;
          _commentsOffset = page.nextOffset ?? _commentsOffset;
          _hasMoreComments = page.hasMore && page.comments.isNotEmpty;
        });
        if (!_hasMoreComments) {
          final total = _comments.fold<int>(
              0, (sum, c) => sum + 1 + _getAllReplies(c).length);
          widget.onCommentCountChanged?.call(total);
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error cargando comentarios: $e'),
            behavior: SnackBarBehavior.floating,
            backgroundColor: AppTheme.errorColor,
          ),
        );
      }
    }
    if (mounted) {
      setState(() {
        if (showSpinner) {
          _isLoading = false;
        }
        if (loadMore) {
          _isLoadingMoreComments = false;
        }
      });
    }
  }

  Future<void> _send({String? stickerUrl}) async {
    final text = _controller.text.trim();
    if ((text.isEmpty && (stickerUrl == null || stickerUrl.isEmpty)) ||
        _isSending) {
      return;
    }
    HapticFeedback.lightImpact();
    setState(() => _isSending = true);
    try {
      await ApiService.addComment(
        widget.postId,
        text,
        parentId: _replyingTo,
        stickerUrl: stickerUrl,
        replyToUsername: _replyingToUsername,
      );
      _controller.clear();
      _replyingTo = null;
      _replyingToUsername = null;
      _showStickers = false;
      _focusNode.unfocus();
      await _load(showSpinner: false);
    } catch (e) {
      if (mounted) {
        final message = e.toString().replaceFirst('Exception: ', '');
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error enviando comentario: $message'),
            behavior: SnackBarBehavior.floating,
            backgroundColor: AppTheme.errorColor,
          ),
        );
      }
    }
    if (mounted) setState(() => _isSending = false);
  }

  Future<void> _deleteComment(CommentModel comment) async {
    final auth = Provider.of<AuthService>(context, listen: false);
    final currentUid = auth.currentUserId;
    final isPrivileged = (widget.currentUser?.isMod ?? false) ||
        (widget.currentUser?.isDev ?? false) ||
        (widget.currentUser?.isCeo ?? false);
    final isOwnComment = comment.isOwnComment ||
        (comment.userId.isNotEmpty &&
            (comment.userId == currentUid ||
                comment.userId == widget.currentUser?.id));
    final isWithin12Hours =
        DateTime.now().difference(comment.createdAt).inHours < 12;

    if (!isPrivileged && (!isOwnComment || !isWithin12Hours)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
              'Solo puedes eliminar comentarios dentro de las primeras 12 horas.'),
          behavior: SnackBarBehavior.floating,
          backgroundColor: Colors.orangeAccent,
        ),
      );
      return;
    }

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text('Eliminar comentario'),
        content: const Text(
            '¿Estás seguro de que quieres eliminar este comentario?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancelar'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            child: const Text('Eliminar'),
          ),
        ],
      ),
    );
    if (ok != true) return;

    try {
      await ApiService.deleteComment(comment.id);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Comentario eliminado'),
            behavior: SnackBarBehavior.floating,
            backgroundColor: Colors.redAccent,
            duration: Duration(seconds: 2),
          ),
        );
      }
      await _load();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error al eliminar: $e'),
            behavior: SnackBarBehavior.floating,
            backgroundColor: AppTheme.errorColor,
          ),
        );
      }
    }
  }

  void _startReply(CommentModel targetComment, {CommentModel? rootComment}) {
    final targetId = targetComment.id;
    setState(() {
      _replyingTo = targetId;
      _replyingToUsername = targetComment.username;
    });

    final mention = '@${targetComment.username} ';
    if (!_controller.text.contains(mention)) {
      _controller.text = '$mention${_controller.text}';
    }
    _controller.selection = TextSelection.fromPosition(
      TextPosition(offset: _controller.text.length),
    );
    _focusNode.requestFocus();
  }

  void _cancelReply() {
    setState(() {
      final oldPrefix =
          _replyingToUsername != null ? '@$_replyingToUsername ' : null;
      _replyingTo = null;
      _replyingToUsername = null;
      if (oldPrefix != null && _controller.text.startsWith(oldPrefix)) {
        _controller.text = _controller.text.substring(oldPrefix.length);
      }
    });
  }

  Future<void> _toggleCommentLike(String commentId) async {
    try {
      await ApiService.toggleCommentLike(commentId);
      await _load(showSpinner: false);
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text('No se pudo actualizar el like: $error'),
          backgroundColor: AppTheme.errorColor,
          behavior: SnackBarBehavior.floating,
        ));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);

    return DraggableScrollableSheet(
      initialChildSize: 0.75,
      minChildSize: 0.4,
      maxChildSize: 0.95,
      expand: false,
      builder: (context, scrollController) {
        return Container(
          decoration: BoxDecoration(
            color: colors.card,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          ),
          child: Column(
            children: [
              Container(
                margin: const EdgeInsets.only(top: 12),
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: colors.subtext.withValues(alpha: 0.3),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Comentarios (${_comments.length})',
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                        color: colors.text,
                      ),
                    ),
                    IconButton(
                      icon: AdaptiveIcon(Icons.close_rounded, color: colors.subtext),
                      onPressed: () => Navigator.pop(context),
                    ),
                  ],
                ),
              ),
              const Divider(height: 1),
              Expanded(
                child: _isLoading
                    ? Center(
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: colors.primary,
                        ),
                      )
                    : _comments.isEmpty
                        ? Center(
                            child: Padding(
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 32),
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Container(
                                    width: 72,
                                    height: 72,
                                    decoration: BoxDecoration(
                                      color: colors.primary
                                          .withValues(alpha: 0.12),
                                      shape: BoxShape.circle,
                                    ),
                                    child: AdaptiveIcon(
                                      Icons.chat_bubble_outline_rounded,
                                      size: 34,
                                      color: colors.primary,
                                    ),
                                  ),
                                  const SizedBox(height: 16),
                                  Text(
                                    'Sin comentarios aún',
                                    style: TextStyle(
                                      color: colors.text,
                                      fontWeight: FontWeight.w800,
                                      fontSize: 16,
                                    ),
                                  ),
                                  const SizedBox(height: 6),
                                  Text(
                                    '¡Sé la primera persona en unirte a la conversación!',
                                    style: TextStyle(
                                      color: colors.subtext,
                                      fontSize: 13,
                                      height: 1.35,
                                    ),
                                    textAlign: TextAlign.center,
                                  ),
                                ],
                              ),
                            ),
                          )
                        : NotificationListener<ScrollNotification>(
                            onNotification: (notification) {
                              if (notification.metrics.pixels <= 80 &&
                                  _hasMoreComments &&
                                  !_isLoadingMoreComments) {
                                _load(showSpinner: false, loadMore: true);
                              }
                              return false;
                            },
                            child: ListView.builder(
                              controller: scrollController,
                              padding: const EdgeInsets.all(12),
                              itemCount: _comments.length +
                                  (_isLoadingMoreComments ? 1 : 0),
                              itemBuilder: (context, i) {
                                if (i == _comments.length) {
                                  return const Padding(
                                    padding: EdgeInsets.all(16),
                                    child: Center(
                                      child: CircularProgressIndicator(),
                                    ),
                                  );
                                }
                                final c = _comments[i];
                                final replies = _getAllReplies(c);
                                return Column(
                                  children: [
                                    _CommentTile(
                                      comment: c,
                                      postAuthorId: widget.postAuthorId,
                                      currentUser: widget.currentUser,
                                      onReply: () => _startReply(c),
                                      onLike: () => _toggleCommentLike(c.id),
                                      onDelete: () => _deleteComment(c),
                                    ),
                                    if (replies.isNotEmpty)
                                      Padding(
                                        padding:
                                            const EdgeInsets.only(left: 44),
                                        child: Column(
                                          children: replies.map((reply) {
                                            return Padding(
                                              padding:
                                                  const EdgeInsets.only(top: 4),
                                              child: _CommentTile(
                                                comment: reply,
                                                isReply: true,
                                                postAuthorId:
                                                    widget.postAuthorId,
                                                currentUser: widget.currentUser,
                                                onReply: () => _startReply(
                                                    reply,
                                                    rootComment: c),
                                                onLike: () =>
                                                    _toggleCommentLike(
                                                        reply.id),
                                                onDelete: () =>
                                                    _deleteComment(reply),
                                              ),
                                            );
                                          }).toList(),
                                        ),
                                      ),
                                  ],
                                );
                              },
                            ),
                          ),
              ),
              if (_replyingTo != null)
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  color: colors.inputBg,
                  child: Row(
                    children: [
                      AdaptiveIcon(Icons.reply_rounded,
                          size: 16, color: colors.primary),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Respondiendo a @$_replyingToUsername',
                          style: TextStyle(
                            color: colors.primary,
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      GestureDetector(
                        onTap: _cancelReply,
                        child: AdaptiveIcon(Icons.close_rounded,
                            size: 16, color: colors.subtext),
                      ),
                    ],
                  ),
                ),
              if (_showStickers) ...[
                Container(
                  height: 200,
                  color: colors.inputBg,
                  child: FutureBuilder<List<Map<String, dynamic>>>(
                    future: ApiService.getApprovedStickers(),
                    builder: (context, snapshot) {
                      if (!snapshot.hasData) {
                        return Center(
                          child: CircularProgressIndicator(
                              strokeWidth: 2, color: colors.primary),
                        );
                      }
                      final stickers = snapshot.data!;
                      if (stickers.isEmpty) {
                        return Center(
                          child: Text('No hay stickers disponibles',
                              style: TextStyle(
                                  color: colors.subtext, fontSize: 12)),
                        );
                      }
                      return GridView.builder(
                        padding: const EdgeInsets.all(8),
                        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount:
                              MediaQuery.of(context).size.width > 600 ? 6 : 4,
                          mainAxisSpacing: 8,
                          crossAxisSpacing: 8,
                          childAspectRatio: 1,
                        ),
                        itemCount: stickers.length,
                        itemBuilder: (context, index) {
                          final st = stickers[index];
                          final url = st['url']?.toString() ?? '';
                          return GestureDetector(
                            onTap: () => _send(stickerUrl: url),
                            child: Container(
                              padding: const EdgeInsets.all(4),
                              decoration: BoxDecoration(
                                color: colors.card,
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                    color:
                                        colors.border.withValues(alpha: 0.5)),
                              ),
                              child: CachedNetworkImage(
                                imageUrl: url,
                                fit: BoxFit.contain,
                                errorWidget: (_, __, ___) =>
                                    const AdaptiveIcon(Icons.broken_image_rounded),
                              ),
                            ),
                          );
                        },
                      );
                    },
                  ),
                ),
              ],
              if (_mentionSuggestions.isNotEmpty)
                Container(
                  margin:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(
                    color: colors.card,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                        color: colors.primary.withValues(alpha: 0.35)),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.1),
                        blurRadius: 8,
                        offset: const Offset(0, 2),
                      ),
                    ],
                  ),
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: _mentionSuggestions.map((user) {
                        return Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 4),
                          child: ActionChip(
                            avatar: CircleAvatar(
                              backgroundImage: user.avatarUrl.isNotEmpty
                                  ? NetworkImage(user.avatarUrl)
                                  : null,
                              child: user.avatarUrl.isEmpty
                                  ? Text(user.username.isNotEmpty
                                      ? user.username[0].toUpperCase()
                                      : '?')
                                  : null,
                            ),
                            label: Text('@${user.username}'),
                            backgroundColor: colors.inputBg,
                            labelStyle: TextStyle(
                              color: colors.primary,
                              fontWeight: FontWeight.w600,
                              fontSize: 12,
                            ),
                            onPressed: () => _selectMention(user),
                          ),
                        );
                      }).toList(),
                    ),
                  ),
                ),
              Padding(
                padding: EdgeInsets.fromLTRB(
                    12, 8, 12, MediaQuery.of(context).viewInsets.bottom + 12),
                child: Row(
                  children: [
                    IconButton(
                      icon: AdaptiveIcon(
                          _showStickers
                              ? Icons.keyboard_rounded
                              : Icons.auto_awesome_rounded,
                          color:
                              _showStickers ? colors.primary : colors.subtext),
                      tooltip: 'Stickers',
                      onPressed: () =>
                          setState(() => _showStickers = !_showStickers),
                    ),
                    Expanded(
                      child: TextField(
                        controller: _controller,
                        focusNode: _focusNode,
                        onChanged: _onTextChanged,
                        minLines: 1,
                        maxLines: 5,
                        keyboardType: TextInputType.multiline,
                        style: TextStyle(color: colors.text, fontSize: 14),
                        decoration: InputDecoration(
                          hintText: _replyingTo != null
                              ? 'Escribe tu respuesta...'
                              : 'Escribe un comentario...',
                          hintStyle: TextStyle(
                              color: colors.subtext.withValues(alpha: 0.7)),
                          filled: true,
                          fillColor: colors.inputBg,
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(24),
                            borderSide: BorderSide(color: colors.border),
                          ),
                          contentPadding: const EdgeInsets.symmetric(
                              horizontal: 16, vertical: 10),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    _isSending
                        ? SizedBox(
                            width: 44,
                            height: 44,
                            child: Center(
                              child: SizedBox(
                                width: 22,
                                height: 22,
                                child: CircularProgressIndicator(
                                    strokeWidth: 2.2, color: colors.primary),
                              ),
                            ),
                          )
                        : Material(
                            color: Colors.transparent,
                            child: InkWell(
                              onTap: _send,
                              borderRadius: BorderRadius.circular(22),
                              child: Container(
                                width: 44,
                                height: 44,
                                decoration: BoxDecoration(
                                  gradient: colors.primaryGradient,
                                  borderRadius: BorderRadius.circular(22),
                                  boxShadow: [
                                    BoxShadow(
                                      color: colors.primary
                                          .withValues(alpha: 0.35),
                                      blurRadius: 8,
                                      offset: const Offset(0, 2),
                                    ),
                                  ],
                                ),
                                child: AdaptiveIcon(Icons.send_rounded,
                                    color: colors.onPrimary, size: 20),
                              ),
                            ),
                          ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _CommentTile extends StatelessWidget {
  final CommentModel comment;
  final bool isReply;
  final String? postAuthorId;
  final UserModel? currentUser;
  final VoidCallback onReply;
  final VoidCallback onLike;
  final VoidCallback? onDelete;

  const _CommentTile({
    required this.comment,
    this.isReply = false,
    this.postAuthorId,
    this.currentUser,
    required this.onReply,
    required this.onLike,
    this.onDelete,
  });

  String _formatDate(DateTime date) {
    final diff = DateTime.now().difference(date);
    if (diff.inMinutes < 1) return 'Ahora';
    if (diff.inMinutes < 60) return '${diff.inMinutes}m';
    if (diff.inHours < 24) return '${diff.inHours}h';
    if (diff.inDays < 7) return '${diff.inDays}d';
    return '${diff.inDays ~/ 7}sem';
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final auth = Provider.of<AuthService>(context, listen: false);
    final currentUid = auth.currentUserId;
    final isPrivileged = (currentUser?.isMod ?? false) ||
        (currentUser?.isDev ?? false) ||
        (currentUser?.isCeo ?? false);
    final isOwnComment = comment.isOwnComment ||
        (comment.userId.isNotEmpty &&
            (comment.userId == currentUid ||
                comment.userId == currentUser?.id));
    final isWithin12Hours =
        DateTime.now().difference(comment.createdAt).inHours < 12;
    final canDelete = isPrivileged || (isOwnComment && isWithin12Hours);
    final isAuthorOfPost = (postAuthorId != null &&
        postAuthorId!.isNotEmpty &&
        comment.userId == postAuthorId);
    final isAnonymous = comment.isAnonymous ||
        comment.username.toLowerCase().startsWith('anonimo') ||
        comment.username.startsWith('Anónimo');

    return Padding(
      padding: EdgeInsets.only(top: isReply ? 2 : 6, bottom: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (isReply)
            Container(
              margin: const EdgeInsets.only(right: 6, top: 8),
              width: 12,
              height: 12,
              decoration: BoxDecoration(
                border: Border(
                  left: BorderSide(color: colors.border, width: 1.5),
                  bottom: BorderSide(color: colors.border, width: 1.5),
                ),
              ),
            ),
          GestureDetector(
            onTap: isAnonymous
                ? null
                : () {
                    if (comment.userId.isNotEmpty) {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => ProfileScreen(userId: comment.userId),
                        ),
                      );
                    }
                  },
            child: CircleAvatar(
              radius: isReply ? 15 : 18,
              backgroundColor: isAnonymous
                  ? const Color(0xFFEEEEEE)
                  : colors.primary.withValues(alpha: 0.15),
              backgroundImage: (comment.avatarUrl.isNotEmpty && !isAnonymous)
                  ? CachedNetworkImageProvider(comment.avatarUrl)
                  : null,
              child: (comment.avatarUrl.isEmpty || isAnonymous)
                  ? (isAnonymous
                      ? const AdaptiveIcon(Icons.remove_red_eye_outlined,
                          color: Color(0xFF777777), size: 14)
                      : Text(
                          comment.username.isNotEmpty
                              ? comment.username[0].toUpperCase()
                              : 'K',
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            color: colors.primary,
                            fontSize: isReply ? 12 : 14,
                          ),
                        ))
                  : null,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: colors.inputBg,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: colors.border.withValues(alpha: 0.5)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: GestureDetector(
                          onTap: isAnonymous
                              ? null
                              : () {
                                  if (comment.userId.isNotEmpty) {
                                    Navigator.push(
                                      context,
                                      MaterialPageRoute(
                                        builder: (_) => ProfileScreen(
                                            userId: comment.userId),
                                      ),
                                    );
                                  }
                                },
                          child: Text(
                            isAnonymous
                                ? comment.username
                                : '@${comment.username}',
                            style: TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 13,
                              color: isAnonymous
                                  ? const Color(0xFF777777)
                                  : colors.text,
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ),
                      if (!isAnonymous) ...[
                        if (comment.isVerified) ...[
                          const SizedBox(width: 4),
                          const AdaptiveIcon(Icons.verified,
                              size: 13, color: Color(0xFF007AFF)),
                        ],
                        if (comment.isMod) ...[
                          const SizedBox(width: 4),
                          AdaptiveIcon(Icons.shield, size: 13, color: colors.primary),
                        ],
                        if (comment.isDev) ...[
                          const SizedBox(width: 4),
                          const AdaptiveIcon(Icons.code,
                              size: 13, color: Colors.purpleAccent),
                        ],
                        if (comment.isCeo) ...[
                          const SizedBox(width: 4),
                          const AdaptiveIcon(Icons.star, size: 13, color: Colors.amber),
                        ],
                        if (comment.isBetatester) ...[
                          const SizedBox(width: 4),
                          const Tooltip(
                            message: 'Betatester Oficial',
                            child: AdaptiveIcon(Icons.science_rounded,
                                size: 13, color: Color(0xFF06B6D4)),
                          ),
                        ],
                        if (comment.isSponsor) ...[
                          const SizedBox(width: 4),
                          const SponsorRoleMark(size: 10),
                        ],
                        if (comment.equippedBadgeId != null &&
                            comment.equippedBadgeId!.isNotEmpty) ...[
                          const SizedBox(width: 4),
                          BadgeIcon(badgeId: comment.equippedBadgeId, size: 13),
                        ],
                      ],
                      if (isAuthorOfPost) ...[
                        const SizedBox(width: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 6, vertical: 1),
                          decoration: BoxDecoration(
                            color: colors.primary.withValues(alpha: 0.15),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            'Autor',
                            style: TextStyle(
                                color: colors.primary,
                                fontSize: 10,
                                fontWeight: FontWeight.w700),
                          ),
                        ),
                      ],
                      const Spacer(),
                      Text(
                        _formatDate(comment.createdAt),
                        style: TextStyle(color: colors.subtext, fontSize: 11),
                      ),
                    ],
                  ),
                  () {
                    String? replyTarget = comment.replyToUsername;
                    if ((replyTarget == null || replyTarget.isEmpty) &&
                        isReply) {
                      final trimmed = comment.content.trim();
                      if (trimmed.startsWith('@')) {
                        final m = RegExp(r'^@([a-zA-Z0-9_\u00C0-\u017F]+)')
                            .firstMatch(trimmed);
                        if (m != null) replyTarget = m.group(1);
                      }
                    }
                    if (isReply &&
                        replyTarget != null &&
                        replyTarget.isNotEmpty) {
                      return Padding(
                        padding: const EdgeInsets.only(top: 3),
                        child: Row(
                          children: [
                            AdaptiveIcon(Icons.reply_rounded,
                                size: 12,
                                color: colors.primary.withValues(alpha: 0.8)),
                            const SizedBox(width: 3),
                            GestureDetector(
                              onTap: () {
                                Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (_) => ProfileScreen(
                                        initialUsername: replyTarget!),
                                  ),
                                );
                              },
                              child: Text(
                                'en respuesta a @$replyTarget',
                                style: TextStyle(
                                  color: colors.primary.withValues(alpha: 0.9),
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ],
                        ),
                      );
                    }
                    return const SizedBox.shrink();
                  }(),
                  if (comment.content.isNotEmpty) ...[
                    const SizedBox(height: 6),
                    _buildCommentContent(comment.content, colors, context),
                  ],
                  if (comment.stickerUrl != null &&
                      comment.stickerUrl!.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(10),
                      child: CachedNetworkImage(
                        imageUrl: comment.stickerUrl!,
                        height: 90,
                        fit: BoxFit.contain,
                        errorWidget: (_, __, ___) =>
                            const AdaptiveIcon(Icons.broken_image_rounded),
                      ),
                    ),
                  ],
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      InkWell(
                        onTap: () {
                          HapticFeedback.lightImpact();
                          onLike();
                        },
                        borderRadius: BorderRadius.circular(10),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 4, vertical: 2),
                          child: Row(
                            children: [
                              AnimatedScale(
                                duration: const Duration(milliseconds: 220),
                                scale: comment.userHasLiked ? 1.2 : 1.0,
                                curve: Curves.elasticOut,
                                child: AdaptiveIcon(
                                  comment.userHasLiked
                                      ? Icons.favorite_rounded
                                      : Icons.favorite_border_rounded,
                                  size: 15,
                                  color: comment.userHasLiked
                                      ? Colors.redAccent
                                      : colors.subtext,
                                ),
                              ),
                              if (comment.likeCount > 0) ...[
                                const SizedBox(width: 4),
                                Text(
                                  '${comment.likeCount}',
                                  style: TextStyle(
                                    color: comment.userHasLiked
                                        ? Colors.redAccent
                                        : colors.subtext,
                                    fontSize: 11,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(width: 18),
                      GestureDetector(
                        onTap: onReply,
                        child: Text(
                          'Responder',
                          style: TextStyle(
                            color: colors.primary,
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      if (canDelete) ...[
                        const Spacer(),
                        GestureDetector(
                          onTap: onDelete,
                          child: AdaptiveIcon(Icons.delete_outline_rounded,
                              size: 16, color: colors.subtext),
                        ),
                      ],
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCommentContent(
      String text, AppColors colors, BuildContext context) {
    if (text.isEmpty) return const SizedBox.shrink();

    final List<InlineSpan> spans = [];
    final RegExp regExp = RegExp(r'(@[a-zA-Z0-9_\u00C0-\u017F]+)');
    int lastMatchEnd = 0;

    for (final match in regExp.allMatches(text)) {
      if (match.start > lastMatchEnd) {
        spans.add(TextSpan(
          text: text.substring(lastMatchEnd, match.start),
          style: TextStyle(color: colors.text, fontSize: 13, height: 1.3),
        ));
      }
      final mention = match.group(0)!;
      final rawUsername = mention.substring(1);
      spans.add(WidgetSpan(
        alignment: PlaceholderAlignment.middle,
        child: GestureDetector(
          onTap: () {
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => ProfileScreen(initialUsername: rawUsername),
              ),
            );
          },
          child: Text(
            mention,
            style: TextStyle(
              color: colors.primary,
              fontWeight: FontWeight.w700,
              fontSize: 13,
            ),
          ),
        ),
      ));
      lastMatchEnd = match.end;
    }

    if (lastMatchEnd < text.length) {
      spans.add(TextSpan(
        text: text.substring(lastMatchEnd),
        style: TextStyle(color: colors.text, fontSize: 13, height: 1.3),
      ));
    }

    return RichText(text: TextSpan(children: spans));
  }
}
