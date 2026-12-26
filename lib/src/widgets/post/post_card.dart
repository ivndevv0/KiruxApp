import 'quoted_response_card.dart';
import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:kirux/src/widgets/common/adaptive_icon.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:dio/dio.dart';
import 'package:path_provider/path_provider.dart';
import 'package:open_filex/open_filex.dart';
import 'package:share_plus/share_plus.dart';
import '../chat/send_to_kirux_sheet.dart';
import '../common/kirux_options_sheet.dart';
import 'package:visibility_detector/visibility_detector.dart';
import '../../models/post/post_model.dart';
import '../../models/user/user_model.dart';
import '../../models/post/poll_model.dart';
import '../../models/post/post_card_theme.dart';
import '../../services/api/api_service.dart';
import '../../services/system/performance_service.dart';
import '../../theme/app_theme.dart';
import '../../utils/url_helper.dart';
import '../../utils/text_parse.dart';
import '../../screens/profile/profile_screen.dart';
import '../../screens/search/search_screen.dart';
import '../../screens/community/community_detail_screen.dart';
import '../../screens/home/post_thread_screen.dart';
import '../../screens/chat/krix_chat_screen.dart';
import '../../models/community/community_model.dart';
import '../common/image_viewer.dart';
import '../sheets/report_sheet.dart';
import 'poll_widget.dart';
import 'link_preview_card.dart';
import 'comments_sheet.dart';
import 'post_video_player.dart';
import '../common/user_avatar.dart';
import '../common/sponsor_role_mark.dart';

int _feedImageDecodeWidth(BuildContext context) =>
    (MediaQuery.of(context).size.width *
            MediaQuery.of(context).devicePixelRatio)
        .round()
        .clamp(480, 1600)
        .toInt();

class PostCard extends StatefulWidget {
  final PostModel post;
  final UserModel? currentUser;
  final FutureOr<void> Function() onLikeToggled;
  final VoidCallback? onDeleted;
  final VoidCallback? onShare;
  final VoidCallback? onRepost;
  final VoidCallback? onEdited;
  final bool fullWidth;
  final VoidCallback? onCommentRequested;

  const PostCard({
    super.key,
    required this.post,
    required this.currentUser,
    required this.onLikeToggled,
    this.onDeleted,
    this.onShare,
    this.onRepost,
    this.onEdited,
    this.fullWidth = false,
    this.onCommentRequested,
  });

  @override
  State<PostCard> createState() => _PostCardState();
}

class _PostCardState extends State<PostCard>
    with SingleTickerProviderStateMixin {
  late AnimationController _heartAnimController;
  late Animation<double> _heartScaleAnim;
  late Animation<double> _heartOpacityAnim;
  bool _showHeartAnim = false;
  int _currentCarouselIndex = 0;
  late PostModel _currentPost;
  bool _likePending = false;
  bool _viewVisible = false;
  bool _viewRequestInFlight = false;
  bool _viewRecordedForPost = false;

  @override
  void initState() {
    super.initState();
    _currentPost = widget.post;
    _heartAnimController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 750),
    );
    _heartScaleAnim = TweenSequence<double>([
      TweenSequenceItem(
          tween: Tween(begin: 0.0, end: 1.3)
              .chain(CurveTween(curve: Curves.elasticOut)),
          weight: 45),
      TweenSequenceItem(
          tween: Tween(begin: 1.3, end: 1.0)
              .chain(CurveTween(curve: Curves.easeInOut)),
          weight: 20),
      TweenSequenceItem(
          tween: Tween(begin: 1.0, end: 0.0)
              .chain(CurveTween(curve: Curves.easeInBack)),
          weight: 35),
    ]).animate(_heartAnimController);

    _heartOpacityAnim = TweenSequence<double>([
      TweenSequenceItem(tween: Tween(begin: 0.0, end: 1.0), weight: 15),
      TweenSequenceItem(tween: ConstantTween(1.0), weight: 55),
      TweenSequenceItem(tween: Tween(begin: 1.0, end: 0.0), weight: 30),
    ]).animate(_heartAnimController);

    _heartAnimController.addStatusListener((status) {
      if (status == AnimationStatus.completed) {
        if (mounted) setState(() => _showHeartAnim = false);
        _heartAnimController.reset();
      }
    });
  }

  @override
  void didUpdateWidget(covariant PostCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.post.id != widget.post.id) {
      _currentPost = widget.post;
      _viewRecordedForPost = false;
    } else if (oldWidget.post != widget.post) {
      _currentPost = widget.post;
    }
    if (oldWidget.currentUser?.id != widget.currentUser?.id &&
        widget.currentUser != null &&
        _viewVisible) {
      _viewRecordedForPost = false;
      unawaited(_recordPostView());
    }
  }

  @override
  void dispose() {
    _heartAnimController.dispose();
    super.dispose();
  }

  void _onDoubleTapLike() {
    HapticFeedback.mediumImpact();
    if (!_currentPost.userHasLiked) {
      unawaited(_handleLikeTap());
    }
    setState(() => _showHeartAnim = true);
    _heartAnimController.forward(from: 0.0);
  }

  Future<void> _handleLikeTap() async {
    if (_likePending) return;
    setState(() => _likePending = true);
    try {
      await widget.onLikeToggled();
    } catch (_) {
    } finally {
      if (mounted) setState(() => _likePending = false);
    }
  }

  void _onPostVisibilityChanged(VisibilityInfo info) {
    if (!mounted) return;
    final viewport = MediaQuery.sizeOf(context).height;
    final visible = info.visibleBounds.height >=
            (info.size.height < viewport ? info.size.height : viewport) * 0.5 &&
        info.visibleFraction > 0;
    if (visible == _viewVisible) return;
    _viewVisible = visible;
    if (visible && !_viewRecordedForPost && !_viewRequestInFlight) {
      unawaited(_recordPostView());
    }
  }

  Future<void> _recordPostView() async {
    if (widget.currentUser == null ||
        _viewRecordedForPost ||
        _viewRequestInFlight) {
      return;
    }
    final postId = _currentPost.id;
    final viewerId = widget.currentUser!.id;
    _viewRequestInFlight = true;
    try {
      final count = await ApiService.recordPostView(postId);
      if (!mounted ||
          postId != _currentPost.id ||
          viewerId != widget.currentUser?.id) return;
      _viewRecordedForPost = true;
      if (count != _currentPost.viewCount) {
        setState(() => _currentPost = _currentPost.copyWith(viewCount: count));
      }
    } catch (_) {
    } finally {
      _viewRequestInFlight = false;
      if (mounted && _viewVisible && viewerId != widget.currentUser?.id) {
        unawaited(_recordPostView());
      }
    }
  }

  Future<void> _downloadPostMedia(String mediaUrl) async {
    if (mediaUrl.isEmpty) return;
    try {
      final directory = await getApplicationDocumentsDirectory();
      final uri = Uri.tryParse(UrlHelper.fixMediaUrl(mediaUrl));
      final segments = uri?.pathSegments ?? const <String>[];
      final filename = segments.isEmpty ? '' : segments.last;
      final dotIndex = filename.lastIndexOf('.');
      final rawExtension =
          dotIndex >= 0 ? filename.substring(dotIndex + 1) : null;
      final extension = rawExtension != null &&
              RegExp(r'^[a-zA-Z0-9]{2,5}$').hasMatch(rawExtension)
          ? rawExtension.toLowerCase()
          : 'jpg';
      final filePath = '${directory.path}/kirux_${_currentPost.id}.$extension';
      await Dio().download(UrlHelper.fixMediaUrl(mediaUrl), filePath);
      if (!mounted) return;
      await OpenFilex.open(filePath);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Archivo descargado')),
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('No se pudo descargar el archivo: $error')),
      );
    }
  }

  Future<void> _sharePost(PostModel post) async {
    final choice = await showKiruxOptionsSheet<String>(
      context,
      title: 'Compartir publicación',
      options: const [
        KiruxSheetOption<String>(
          value: 'dm',
          label: 'Enviar por mensajes (DMs)',
          subtitle: 'Compártelo directamente en un chat de Kirux',
          icon: Icons.send_rounded,
        ),
        KiruxSheetOption<String>(
          value: 'link',
          label: 'Compartir enlace',
          subtitle: 'Enviar el enlace en otras apps',
          icon: Icons.ios_share_rounded,
        ),
        KiruxSheetOption<String>(
          value: 'copy',
          label: 'Copiar enlace',
          subtitle: 'Copiar URL de la publicación al portapapeles',
          icon: Icons.link_rounded,
        ),
      ],
    );
    if (!mounted || choice == null) return;
    final appLink = 'https://kirux.eu/post/${post.id}';
    if (choice == 'dm') {
      await showSendToKiruxSheet(
        context,
        postId: post.id,
        preview: post.cleanContent,
      );
    } else if (choice == 'link') {
      if (widget.onShare != null) {
        widget.onShare!();
      } else {
        final text = post.cleanContent.isEmpty
            ? appLink
            : '${post.cleanContent}\n\n$appLink';
        await SharePlus.instance.share(ShareParams(text: text));
      }
    } else if (choice == 'copy') {
      await Clipboard.setData(ClipboardData(text: appLink));
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Enlace copiado al portapapeles'),
            behavior: SnackBarBehavior.floating,
            duration: Duration(seconds: 2),
          ),
        );
      }
    }
  }

  void _showImageViewer(BuildContext context, String imageUrl) {
    final post = _currentPost;
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ImageViewerScreen(
          imageUrl: imageUrl,
          postId: post.id,
          isLiked: post.userHasLiked,
          likeCount: post.likeCount,
          commentCount: post.commentCount,
          onLike: _handleLikeTap,
          onComment: () => _openComments(context),
          onBookmarkToggle: () => ApiService.toggleBookmark(post.id),
          onShare: () => _sharePost(post),
        ),
      ),
    );
  }

  String _formatDate(DateTime date) {
    final diff = DateTime.now().difference(date);
    if (diff.inSeconds < 60) return 'Ahora';
    if (diff.inMinutes < 60) return '${diff.inMinutes}m';
    if (diff.inHours < 24) return '${diff.inHours}h';
    if (diff.inDays < 7) return '${diff.inDays}d';
    return '${date.day}/${date.month}';
  }

  PollModel? _extractPoll(String content) {
    try {
      final pollJson = _extractTagContent(content, '[POLL:');
      if (pollJson != null) {
        final data = jsonDecode(pollJson) as Map<String, dynamic>;
        return PollModel.fromJson(data, currentUserId: widget.currentUser?.id);
      }
    } catch (_) {}
    return null;
  }

  String? _extractTagContent(String content, String prefix) {
    final start = content.indexOf(prefix);
    if (start == -1) return null;
    final jsonStart = start + prefix.length;
    if (jsonStart >= content.length) return null;
    int depth = 0;
    int i = jsonStart;
    while (i < content.length) {
      final ch = content[i];
      if (ch == '{' || ch == '[') {
        depth++;
      } else if (ch == '}' || ch == ']') {
        if (depth > 0) {
          depth--;
        } else {
          return content.substring(jsonStart, i);
        }
      }
      i++;
    }
    return null;
  }

  String? _extractFeeling(String content) {
    try {
      final match = RegExp(r'\[SENTIMIENTO:(.*?)\]').firstMatch(content);
      return match?.group(1)?.trim();
    } catch (_) {}
    return null;
  }

  String? _extractLocation(String content) {
    try {
      final match = RegExp(r'\[UBICACION:(.*?)\]').firstMatch(content);
      return match?.group(1)?.trim();
    } catch (_) {}
    return null;
  }

  String? _extractMusic(String content) {
    try {
      final match = RegExp(r'\[MUSI(?:CA|C):(.*?)\]', caseSensitive: false)
          .firstMatch(content);
      return match?.group(1)?.trim();
    } catch (_) {}
    return null;
  }

  PostCardTheme? _extractCardTheme(String content) {
    return PostCardTheme.extractFromContent(content);
  }

  String? _extractCardBg(String content) {
    try {
      final match = RegExp(r'\[CARD_BG:(.*?)\]').firstMatch(content);
      return match?.group(1)?.trim();
    } catch (_) {}
    return null;
  }

  String? _extractFirstUrl(String content) {
    final match = RegExp(r'https?://[^\s]+').firstMatch(content);
    return match?.group(0);
  }

  String? _extractSticker(String content) {
    try {
      final match = RegExp(r'\[STICKER:(.*?)\]', caseSensitive: false)
          .firstMatch(content);
      return match?.group(1)?.trim();
    } catch (_) {}
    return null;
  }

  String _cleanContent(String content) {
    return PostModel.formatCleanContent(content);
  }

  String _detailTimestamp(BuildContext context, DateTime date) {
    final local = date.toLocal();
    final labels = MaterialLocalizations.of(context);
    return '${labels.formatTimeOfDay(TimeOfDay.fromDateTime(local))} · ${labels.formatShortDate(local)}';
  }

  void _openThread() {
    final post = _currentPost;
    Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => PostThreadScreen(
        postId: post.id,
        initialPost: post,
        currentUser: widget.currentUser,
      ),
    ));
  }

  void _openComments(BuildContext context) {
    final onCommentRequested = widget.onCommentRequested;
    if (onCommentRequested != null) {
      onCommentRequested();
      return;
    }
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => CommentsSheet(
        postId: _currentPost.id,
        postAuthorId: _currentPost.userId,
        currentUser: widget.currentUser,
        onCommentCountChanged: (newCount) {
          if (mounted) {
            setState(() {
              _currentPost = _currentPost.copyWith(commentCount: newCount);
            });
          }
        },
      ),
    );
  }

  void _defaultRepost(BuildContext context) {
    if (_currentPost.isAnonymous) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('No se puede responder a contenido anónimo'),
          behavior: SnackBarBehavior.floating,
          backgroundColor: AppTheme.errorColor,
        ),
      );
      return;
    }

    final colors = AppColors.of(context);
    final textController = TextEditingController();

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        return Padding(
          padding:
              EdgeInsets.only(bottom: MediaQuery.of(ctx).viewInsets.bottom),
          child: Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: colors.cardElevated,
              borderRadius:
                  const BorderRadius.vertical(top: Radius.circular(28)),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Container(
                    width: 36,
                    height: 4,
                    decoration: BoxDecoration(
                      color: colors.border,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  'Responder',
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 18,
                    color: colors.text,
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  '¿Qué opinas de este post?',
                  style: TextStyle(fontSize: 14, color: colors.subtext),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: textController,
                  maxLines: 4,
                  autofocus: true,
                  style: TextStyle(color: colors.text),
                  decoration: InputDecoration(
                    hintText: 'Escribe tu opinión...',
                    hintStyle:
                        TextStyle(color: colors.subtext.withValues(alpha: 0.7)),
                    filled: true,
                    fillColor: colors.inputBg,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: BorderSide(color: colors.border),
                    ),
                    contentPadding: const EdgeInsets.all(14),
                  ),
                ),
                const SizedBox(height: 16),
                ElevatedButton(
                  onPressed: () async {
                    final text = textController.text.trim();
                    final finalContent =
                        text.isNotEmpty ? '[Repost opinion]: $text' : '';
                    Navigator.pop(ctx);
                    try {
                      await ApiService.repostPost(
                          _currentPost.id, finalContent);
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: const Text('¡Respuesta publicada!'),
                            behavior: SnackBarBehavior.floating,
                            backgroundColor: colors.primary,
                          ),
                        );
                      }
                    } catch (e) {
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text('Error: $e'),
                            behavior: SnackBarBehavior.floating,
                            backgroundColor: AppTheme.errorColor,
                          ),
                        );
                      }
                    }
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: colors.primary,
                    foregroundColor: colors.onPrimary,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14)),
                  ),
                  child: const Text('Responder',
                      style: TextStyle(fontWeight: FontWeight.w700)),
                ),
                const SizedBox(height: 8),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _togglePin() async {
    try {
      final newStatus = await ApiService.togglePinPost(_currentPost.id);
      if (mounted) {
        setState(() {
          _currentPost = _currentPost.copyWith(isPinned: newStatus);
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(newStatus
                ? 'Publicación fijada en tu perfil'
                : 'Publicación desfijada'),
            behavior: SnackBarBehavior.floating,
            backgroundColor: AppTheme.primaryColor,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error: $e'),
            behavior: SnackBarBehavior.floating,
            backgroundColor: AppTheme.errorColor,
          ),
        );
      }
    }
  }

  void _editPost(BuildContext context) {
    final colors = AppColors.of(context);
    final controller =
        TextEditingController(text: _cleanContent(_currentPost.content));
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.of(ctx).viewInsets.bottom),
        child: Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: colors.cardElevated,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('Editar publicación',
                  style: TextStyle(
                      color: colors.text,
                      fontWeight: FontWeight.bold,
                      fontSize: 16)),
              const SizedBox(height: 12),
              TextField(
                controller: controller,
                maxLines: 4,
                style: TextStyle(color: colors.text),
                decoration: InputDecoration(
                  hintText: 'Edita tu publicación...',
                  hintStyle: TextStyle(color: colors.subtext),
                  filled: true,
                  fillColor: colors.inputBg,
                  border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(16),
                      borderSide: BorderSide(color: colors.border)),
                ),
              ),
              const SizedBox(height: 12),
              ElevatedButton(
                onPressed: () async {
                  final text = controller.text.trim();
                  final messenger = ScaffoldMessenger.of(context);
                  Navigator.pop(ctx);
                  try {
                    final fullUpdatedContent = PostModel.preserveMetadataTags(
                        _currentPost.content, text);
                    await ApiService.editPost(
                        _currentPost.id, fullUpdatedContent);
                    if (mounted) {
                      setState(() {
                        _currentPost = _currentPost.copyWith(
                            content: fullUpdatedContent, isEdited: true);
                      });
                      widget.onEdited?.call();
                    }
                  } catch (e) {
                    if (mounted) {
                      messenger
                          .showSnackBar(SnackBar(content: Text('Error: $e')));
                    }
                  }
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: colors.primary,
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14)),
                ),
                child: const Text('Guardar cambios',
                    style: TextStyle(
                        color: Colors.white, fontWeight: FontWeight.bold)),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _deletePost(BuildContext context) async {
    final colors = AppColors.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: colors.card,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: Colors.redAccent.withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(10),
              ),
              child: const AdaptiveIcon(Icons.delete_forever_rounded,
                  color: Colors.redAccent, size: 22),
            ),
            const SizedBox(width: 12),
            Text(
              '¿Eliminar publicación?',
              style: TextStyle(
                  color: colors.text,
                  fontWeight: FontWeight.bold,
                  fontSize: 17),
            ),
          ],
        ),
        content: Text(
          'Esta acción no se puede deshacer. La publicación se borrará permanentemente de Kirux.',
          style: TextStyle(color: colors.subtext, fontSize: 14, height: 1.4),
        ),
        actionsPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text('Cancelar',
                style: TextStyle(
                    color: colors.subtext, fontWeight: FontWeight.w600)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.redAccent,
              elevation: 0,
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12)),
            ),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Eliminar',
                style: TextStyle(
                    color: Colors.white, fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    try {
      await ApiService.deletePost(_currentPost.id);
      if (mounted) {
        messenger.showSnackBar(
          const SnackBar(
            content: Text('Publicación eliminada correctamente'),
            backgroundColor: Colors.black87,
            behavior: SnackBarBehavior.floating,
            duration: Duration(seconds: 2),
          ),
        );
      }
      widget.onDeleted?.call();
    } catch (e) {
      if (mounted) {
        messenger.showSnackBar(
          SnackBar(
            content: Text('No se pudo eliminar la publicación: $e'),
            backgroundColor: Colors.redAccent,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final post = _currentPost;
    final currentUser = widget.currentUser;
    final colors = AppColors.of(context);
    final isOwner = post.isOwnPost ||
        (currentUser != null && currentUser.id == post.userId);
    final canDelete = isOwner ||
        (currentUser?.isAdmin ?? false) ||
        (currentUser?.isMod ?? false) ||
        (currentUser?.isDev ?? false) ||
        (currentUser?.isCeo ?? false);
    final cardColor = colors.card;
    final textColor = colors.text;
    final subColor = colors.subtext;
    final mediaPreviewHeight = (MediaQuery.of(context).size.width * 0.76)
        .clamp(230.0, 380.0)
        .toDouble();

    final mediaList = post.imageUrls.isNotEmpty
        ? post.imageUrls
        : (post.imageUrl != null && post.imageUrl!.isNotEmpty
            ? [post.imageUrl!]
            : <String>[]);
    final effectiveVideoUrl = post.videoUrl ??
        (mediaList.isNotEmpty && UrlHelper.isVideoUrl(mediaList.first)
            ? mediaList.first
            : null);
    final imageMediaList =
        mediaList.where((u) => !UrlHelper.isVideoUrl(u)).toList();
    final detectedUrl = _extractFirstUrl(post.content);
    final poll = post.repostInfo != null
        ? null
        : (post.pollData ?? _extractPoll(post.content));

    return VisibilityDetector(
      key: Key('post-view-${post.id}'),
      onVisibilityChanged: _onPostVisibilityChanged,
      child: GestureDetector(
        behavior: HitTestBehavior.translucent,
        excludeFromSemantics: true,
        onTap: widget.fullWidth ? null : _openThread,
        child: Container(
          margin: widget.fullWidth
              ? EdgeInsets.zero
              : const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
          decoration: widget.fullWidth
              ? null
              : BoxDecoration(
                  color: cardColor,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                    color: post.isPinned
                        ? AppTheme.primaryColor.withValues(alpha: 0.4)
                        : colors.border.withValues(alpha: 0.5),
                    width: post.isPinned ? 1.2 : 0.8,
                  ),
                  boxShadow: colors.cardShadow,
                ),
          child: Stack(
            alignment: Alignment.center,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (post.isPinned)
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 14, vertical: 5),
                      decoration: BoxDecoration(
                        color: AppTheme.primaryColor.withValues(alpha: 0.08),
                        borderRadius: const BorderRadius.vertical(
                            top: Radius.circular(17)),
                      ),
                      child: Row(
                        children: [
                          AdaptiveIcon(Icons.push_pin_rounded,
                              size: 12,
                              color:
                                  AppTheme.primaryColor.withValues(alpha: 0.7)),
                          const SizedBox(width: 5),
                          Text(
                            'Publicación fijada',
                            style: TextStyle(
                              color:
                                  AppTheme.primaryColor.withValues(alpha: 0.85),
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              letterSpacing: 0.2,
                            ),
                          ),
                        ],
                      ),
                    ),
                  if (post.repostInfo != null)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
                      child: Container(
                        constraints: const BoxConstraints(minHeight: 32),
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 6),
                        decoration: BoxDecoration(
                          color: Colors.transparent,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            AdaptiveIcon(Icons.reply_rounded,
                                size: 14, color: colors.subtext),
                            const SizedBox(width: 6),
                            Flexible(
                              child: Text(
                                '@${post.username} respondió',
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: colors.primary,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  if (post.communityId != null &&
                      (post.communitySlug != null ||
                          post.communityName != null))
                    Padding(
                      padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(10),
                        onTap: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => CommunityDetailScreen(
                                community: CommunityModel(
                                  id: post.communityId!,
                                  name: post.communityName ?? 'Comunidad',
                                  slug: post.communitySlug ?? 'comunidad',
                                ),
                              ),
                            ),
                          );
                        },
                        child: Container(
                          constraints: const BoxConstraints(minHeight: 36),
                          padding: const EdgeInsets.symmetric(
                              horizontal: 10, vertical: 7),
                          decoration: BoxDecoration(
                            color: colors.primary.withValues(alpha: 0.08),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                              color: colors.primary.withValues(alpha: 0.25),
                              width: 1,
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              AdaptiveIcon(Icons.hub_rounded,
                                  size: 13, color: colors.primary),
                              const SizedBox(width: 6),
                              Text(
                                'c/${post.communitySlug ?? post.communityName}',
                                style: TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w800,
                                  color: colors.primary,
                                ),
                              ),
                              const SizedBox(width: 4),
                              AdaptiveIcon(Icons.arrow_forward_ios_rounded,
                                  size: 9,
                                  color: colors.primary.withValues(alpha: 0.7)),
                            ],
                          ),
                        ),
                      ),
                    ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(12, 10, 8, 4),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        if (!post.isAnonymous) ...[
                          UserAvatar(
                            radius: 20,
                            imageUrl: post.avatarUrl,
                            username: post.username,
                            onTap: () => Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) =>
                                    ProfileScreen(userId: post.userId),
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                        ],
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Flexible(
                                    child: GestureDetector(
                                      onTap: post.isAnonymous
                                          ? null
                                          : () => Navigator.push(
                                                context,
                                                MaterialPageRoute(
                                                  builder: (_) => ProfileScreen(
                                                      userId: post.userId),
                                                ),
                                              ),
                                      child: Text(
                                        post.isAnonymous
                                            ? 'Anónimo'
                                            : '@${post.username}',
                                        style: TextStyle(
                                          fontWeight: FontWeight.w700,
                                          fontSize: 14,
                                          color: textColor,
                                        ),
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                  ),
                                  if (!post.isAnonymous) ...[
                                    if (post.isVerified) ...[
                                      const SizedBox(width: 4),
                                      const AdaptiveIcon(Icons.verified_rounded,
                                          size: 14, color: Color(0xFF007AFF)),
                                    ],
                                    if (post.isMod) ...[
                                      const SizedBox(width: 3),
                                      AdaptiveIcon(Icons.shield_rounded,
                                          size: 13, color: colors.primary),
                                    ],
                                    if (post.isDev) ...[
                                      const SizedBox(width: 3),
                                      const AdaptiveIcon(Icons.code_rounded,
                                          size: 13, color: Colors.purpleAccent),
                                    ],
                                    if (post.isCeo) ...[
                                      const SizedBox(width: 3),
                                      const AdaptiveIcon(Icons.star_rounded,
                                          size: 13, color: Colors.amber),
                                    ],
                                    if (post.isBetaTester) ...[
                                      const SizedBox(width: 3),
                                      const AdaptiveIcon(Icons.science_rounded,
                                          size: 13, color: Color(0xFF06B6D4)),
                                    ],
                                    if (post.isSponsor) ...[
                                      const SizedBox(width: 3),
                                      const SponsorRoleMark(size: 10),
                                    ],
                                  ],
                                ],
                              ),
                              const SizedBox(height: 1),
                              Row(
                                children: [
                                  Text(
                                    _formatDate(post.createdAt),
                                    style: TextStyle(
                                        color: subColor.withValues(alpha: 0.75),
                                        fontSize: 11.5),
                                  ),
                                  if (post.isEdited) ...[
                                    const SizedBox(width: 4),
                                    Text(
                                      '· editado',
                                      style: TextStyle(
                                          color:
                                              subColor.withValues(alpha: 0.55),
                                          fontSize: 11),
                                    ),
                                  ],
                                ],
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          tooltip: 'Opciones de la publicación',
                          icon: AdaptiveIcon(Icons.more_horiz_rounded,
                              color: subColor.withValues(alpha: 0.7), size: 20),
                          onPressed: () async {
                            final options = <KiruxSheetOption<String>>[
                              if (imageMediaList.isNotEmpty ||
                                  effectiveVideoUrl != null)
                                const KiruxSheetOption<String>(
                                  value: 'download',
                                  label: 'Descargar',
                                  icon: Icons.download_rounded,
                                  color: Colors.lightBlueAccent,
                                ),
                              if (isOwner) ...[
                                KiruxSheetOption<String>(
                                  value: 'pin',
                                  label: post.isPinned
                                      ? 'Desfijar del perfil'
                                      : 'Fijar en el perfil',
                                  icon: Icons.push_pin_rounded,
                                  color: colors.primary,
                                ),
                                const KiruxSheetOption<String>(
                                  value: 'edit',
                                  label: 'Editar publicación',
                                  icon: Icons.edit_rounded,
                                  color: Colors.blueAccent,
                                ),
                              ],
                              if (canDelete)
                                const KiruxSheetOption<String>(
                                  value: 'delete',
                                  label: 'Eliminar',
                                  icon: Icons.delete_outline_rounded,
                                  destructive: true,
                                ),
                              if (!isOwner)
                                const KiruxSheetOption<String>(
                                  value: 'report',
                                  label: 'Reportar',
                                  icon: Icons.flag_outlined,
                                  color: Colors.orangeAccent,
                                ),
                            ];
                            if (options.isEmpty) return;
                            final val = await showKiruxOptionsSheet<String>(
                              context,
                              title: 'Opciones',
                              options: options,
                            );
                            if (!mounted || val == null) return;
                            if (val == 'pin') {
                              _togglePin();
                            } else if (val == 'edit') {
                              _editPost(context);
                            } else if (val == 'delete') {
                              _deletePost(context);
                            } else if (val == 'report') {
                              showModalBottomSheet(
                                context: context,
                                isScrollControlled: true,
                                backgroundColor: Colors.transparent,
                                builder: (_) => ReportSheet(
                                    postId: post.id,
                                    reportedUserId: post.userId),
                              );
                            } else if (val == 'download') {
                              final url = imageMediaList.isNotEmpty
                                  ? imageMediaList.first
                                  : effectiveVideoUrl;
                              if (url != null)
                                unawaited(_downloadPostMedia(url));
                            }
                          },
                        ),
                      ],
                    ),
                  ),
                  if (_extractFeeling(post.content) != null ||
                      _extractLocation(post.content) != null ||
                      _extractMusic(post.content) != null)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(14, 2, 14, 6),
                      child: Wrap(
                        spacing: 6,
                        runSpacing: 4,
                        children: [
                          if (_extractFeeling(post.content) != null)
                            _buildTagChip('feeling',
                                _extractFeeling(post.content)!, colors),
                          if (_extractLocation(post.content) != null)
                            _buildTagChip('location',
                                _extractLocation(post.content)!, colors),
                          if (_extractMusic(post.content) != null)
                            _buildTagChip(
                                'music', _extractMusic(post.content)!, colors),
                        ],
                      ),
                    ),
                  GestureDetector(
                    onTap: widget.fullWidth ? null : _openThread,
                    onDoubleTap: _onDoubleTapLike,
                    behavior: HitTestBehavior.opaque,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (post.repostInfo != null) ...[
                          if (post.repostInfo!.commentary != null &&
                              post.repostInfo!.commentary!.isNotEmpty)
                            Padding(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 16, vertical: 6),
                              child: _buildPostFormattedText(
                                context,
                                post.repostInfo!.commentary!,
                                textColor,
                                colors,
                              ),
                            ),
                          _buildQuotedPostCard(
                            context,
                            post.repostInfo!,
                            colors,
                            textColor,
                            subColor,
                          ),
                        ] else if (_extractCardBg(post.content) != null &&
                            mediaList.isEmpty) ...[
                          _buildFestiveCardBg(_extractCardBg(post.content)!,
                              _cleanContent(post.content)),
                        ] else if (_extractCardTheme(post.content) != null &&
                            mediaList.isEmpty) ...[
                          _buildThemedCard(_extractCardTheme(post.content)!,
                              _cleanContent(post.content)),
                        ] else if (_cleanContent(post.content).isNotEmpty) ...[
                          Padding(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 16, vertical: 6),
                            child: _buildPostFormattedText(
                              context,
                              _cleanContent(post.content),
                              textColor,
                              colors,
                            ),
                          ),
                        ],
                        if ((post.stickerUrl ??
                                    _extractSticker(post.content)) !=
                                null &&
                            (post.stickerUrl ?? _extractSticker(post.content))!
                                .isNotEmpty)
                          Padding(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 16, vertical: 8),
                            child: Center(
                              child: Container(
                                constraints: const BoxConstraints(
                                    maxHeight: 160, maxWidth: 160),
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(16),
                                ),
                                child: ClipRRect(
                                  borderRadius: BorderRadius.circular(16),
                                  child: CachedNetworkImage(
                                    imageUrl: UrlHelper.thumbnailUrl(
                                      (post.stickerUrl ??
                                          _extractSticker(post.content))!,
                                      width: 320,
                                    ),
                                    memCacheWidth: 320,
                                    fit: BoxFit.contain,
                                    placeholder: (_, __) => const SizedBox(
                                      width: 80,
                                      height: 80,
                                      child: Center(
                                          child: CircularProgressIndicator(
                                              strokeWidth: 2)),
                                    ),
                                    errorWidget: (_, __, ___) => Container(
                                      width: 120,
                                      height: 100,
                                      color: colors.inputBg,
                                      alignment: Alignment.center,
                                      child: AdaptiveIcon(
                                          Icons.broken_image_rounded,
                                          color: colors.subtext,
                                          size: 32),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        if (detectedUrl != null &&
                            !UrlHelper.isMediaUrl(detectedUrl) &&
                            mediaList.isEmpty &&
                            (post.stickerUrl ??
                                    _extractSticker(post.content)) ==
                                null)
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 14),
                            child: LinkPreviewCard(url: detectedUrl),
                          ),
                        if (poll != null)
                          PostPollWidget(
                            postId: post.id,
                            poll: poll,
                            centerOptions: post.isAnonymous,
                          ),
                        if (post.repostInfo == null &&
                            imageMediaList.length > 1) ...[
                          const SizedBox(height: 6),
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 12),
                            child: Column(
                              children: [
                                SizedBox(
                                  height: mediaPreviewHeight,
                                  child: ClipRRect(
                                    borderRadius: BorderRadius.circular(16),
                                    child: PageView.builder(
                                      itemCount: imageMediaList.length,
                                      onPageChanged: (idx) => setState(
                                          () => _currentCarouselIndex = idx),
                                      itemBuilder: (ctx, i) {
                                        final imgUrl = imageMediaList[i];
                                        return GestureDetector(
                                          onTap: () =>
                                              _showImageViewer(context, imgUrl),
                                          child: CachedNetworkImage(
                                            imageUrl: UrlHelper.thumbnailUrl(
                                              imgUrl,
                                              width: _feedImageDecodeWidth(
                                                  context),
                                            ),
                                            fit: BoxFit.contain,
                                            width: double.infinity,
                                            height: mediaPreviewHeight,
                                            memCacheWidth:
                                                _feedImageDecodeWidth(context),
                                            placeholder: (_, __) => Container(
                                              color: colors.inputBg,
                                              child: const Center(
                                                  child:
                                                      CircularProgressIndicator(
                                                          strokeWidth: 2)),
                                            ),
                                            errorWidget: (_, __, ___) =>
                                                Container(
                                              color: colors.inputBg,
                                              child: Center(
                                                child: Column(
                                                  mainAxisSize:
                                                      MainAxisSize.min,
                                                  children: [
                                                    AdaptiveIcon(
                                                        Icons
                                                            .broken_image_rounded,
                                                        color: colors.subtext,
                                                        size: 36),
                                                    const SizedBox(height: 6),
                                                    Text(
                                                        'No se pudo cargar la imagen',
                                                        style: TextStyle(
                                                            color:
                                                                colors.subtext,
                                                            fontSize: 12)),
                                                  ],
                                                ),
                                              ),
                                            ),
                                          ),
                                        );
                                      },
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 8),
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: List.generate(
                                    imageMediaList.length,
                                    (idx) => AnimatedContainer(
                                      duration:
                                          const Duration(milliseconds: 250),
                                      curve: Curves.easeOutCubic,
                                      margin: const EdgeInsets.symmetric(
                                          horizontal: 3),
                                      width:
                                          _currentCarouselIndex == idx ? 20 : 6,
                                      height: 6,
                                      decoration: BoxDecoration(
                                        color: _currentCarouselIndex == idx
                                            ? colors.primary
                                            : colors.subtext
                                                .withValues(alpha: 0.35),
                                        borderRadius: BorderRadius.circular(3),
                                        boxShadow: _currentCarouselIndex == idx
                                            ? []
                                            : null,
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ] else if (post.repostInfo == null &&
                            imageMediaList.length == 1) ...[
                          const SizedBox(height: 6),
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 12),
                            child: GestureDetector(
                              onTap: () => _showImageViewer(
                                  context, imageMediaList.first),
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(16),
                                child: CachedNetworkImage(
                                  imageUrl: UrlHelper.thumbnailUrl(
                                    imageMediaList.first,
                                    width: _feedImageDecodeWidth(context),
                                  ),
                                  width: double.infinity,
                                  fit: BoxFit.contain,
                                  memCacheWidth: _feedImageDecodeWidth(context),
                                  placeholder: (_, __) => Container(
                                    height: mediaPreviewHeight,
                                    color: colors.inputBg,
                                    child: Center(
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                        valueColor:
                                            AlwaysStoppedAnimation<Color>(
                                                colors.primary),
                                      ),
                                    ),
                                  ),
                                  errorWidget: (_, __, ___) => Container(
                                    height: mediaPreviewHeight,
                                    color: colors.inputBg,
                                    child: Center(
                                      child: Column(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          AdaptiveIcon(
                                              Icons.broken_image_rounded,
                                              color: colors.subtext,
                                              size: 36),
                                          const SizedBox(height: 6),
                                          Text('No se pudo cargar la imagen',
                                              style: TextStyle(
                                                  color: colors.subtext,
                                                  fontSize: 12)),
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                        if (effectiveVideoUrl != null) ...[
                          const SizedBox(height: 8),
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 12),
                            child: PostVideoPlayer(
                              videoUrl: effectiveVideoUrl,
                              postId: post.id,
                              initiallyLiked: post.userHasLiked,
                              onDoubleTapLike:
                                  post.userHasLiked ? null : _onDoubleTapLike,
                              thumbnailUrl: imageMediaList.isNotEmpty
                                  ? UrlHelper.thumbnailUrl(
                                      imageMediaList.first,
                                      width: _feedImageDecodeWidth(context),
                                    )
                                  : (post.imageUrl != null &&
                                          !UrlHelper.isVideoUrl(post.imageUrl!)
                                      ? UrlHelper.thumbnailUrl(
                                          post.imageUrl,
                                          width: _feedImageDecodeWidth(context),
                                        )
                                      : null),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(6, 2, 6, 10),
                    child: Column(
                      children: [
                        Divider(
                          height: 1,
                          thickness: 0.5,
                          color: colors.border.withValues(alpha: 0.35),
                          indent: 8,
                          endIndent: 8,
                        ),
                        const SizedBox(height: 2),
                        if (widget.fullWidth)
                          Padding(
                            padding: const EdgeInsets.fromLTRB(10, 12, 10, 4),
                            child: Align(
                              alignment: AlignmentDirectional.centerStart,
                              child: Text(
                                _detailTimestamp(context, post.createdAt),
                                style: TextStyle(color: subColor, fontSize: 13),
                              ),
                            ),
                          ),
                        LayoutBuilder(
                          builder: (context, constraints) =>
                              SingleChildScrollView(
                            scrollDirection: Axis.horizontal,
                            child: ConstrainedBox(
                              constraints: BoxConstraints(
                                  minWidth: constraints.maxWidth),
                              child: Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  _LikeActionBtn(
                                    liked: post.userHasLiked,
                                    label: AppTheme.formatCount(post.likeCount),
                                    onTap: () {
                                      if (!_likePending)
                                        unawaited(_handleLikeTap());
                                    },
                                  ),
                                  _ActionBtn(
                                    icon: Icons.chat_bubble_outline_rounded,
                                    color: subColor,
                                    label:
                                        AppTheme.formatCount(post.commentCount),
                                    tooltip: 'Ver comentarios',
                                    onTap: () => _openComments(context),
                                  ),
                                  _BookmarkActionBtn(postId: post.id),
                                  _ActionBtn(
                                    icon: Icons.share_outlined,
                                    color: subColor,
                                    label: '',
                                    tooltip: 'Compartir publicación',
                                    onTap: () => _sharePost(post),
                                  ),
                                  _ActionBtn(
                                    icon: Icons.repeat_rounded,
                                    color: subColor,
                                    label: '',
                                    tooltip: 'Repostear',
                                    onTap: widget.onRepost ??
                                        () => _defaultRepost(context),
                                  ),
                                  SizedBox(
                                    height: 18,
                                    child: VerticalDivider(
                                        width: 8,
                                        thickness: 1,
                                        color: colors.border),
                                  ),
                                  Padding(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 4),
                                    child: Semantics(
                                      label:
                                          '${post.viewCount} visualizaciones',
                                      excludeSemantics: true,
                                      child: Row(
                                        children: [
                                          AdaptiveIcon(
                                              Icons.visibility_outlined,
                                              color: subColor,
                                              size: 19),
                                          const SizedBox(width: 4),
                                          Text(
                                              AppTheme.formatCount(
                                                  post.viewCount),
                                              style: TextStyle(
                                                  color: subColor,
                                                  fontSize: 12,
                                                  fontWeight: FontWeight.w600)),
                                        ],
                                      ),
                                    ),
                                  ),
                                  IconButton(
                                    tooltip:
                                        'Preguntar a Krix sobre esta publicación',
                                    onPressed: () => Navigator.of(context).push(
                                      MaterialPageRoute<void>(
                                        builder: (_) => KrixChatScreen(
                                          initialPrompt:
                                              'Explica esta publicación de Kirux: ${post.cleanContent}\nhttps://kirux.eu/post/${post.id}',
                                        ),
                                      ),
                                    ),
                                    icon: ClipOval(
                                      child: Image.asset(
                                          'assets/images/krix.jpeg',
                                          width: 23,
                                          height: 23,
                                          fit: BoxFit.cover),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              if (_showHeartAnim)
                Positioned.fill(
                  child: IgnorePointer(
                    child: Center(
                      child: AnimatedBuilder(
                        animation: _heartAnimController,
                        builder: (context, child) {
                          return Opacity(
                            opacity: _heartOpacityAnim.value.clamp(0.0, 1.0),
                            child: Transform.scale(
                              scale: _heartScaleAnim.value,
                              child: Container(
                                padding: const EdgeInsets.all(20),
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                ),
                                child: AdaptiveIcon(Icons.favorite_rounded,
                                    color: colors.primary, size: 90),
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTagChip(String type, String value, AppColors colors) {
    IconData icon;
    Color chipColor;
    Color iconColor;

    switch (type) {
      case 'feeling':
        icon = Icons.sentiment_satisfied_alt_rounded;
        chipColor = const Color(0xFFF59E0B);
        iconColor = const Color(0xFFF59E0B);
        break;
      case 'location':
        icon = Icons.location_on_rounded;
        chipColor = const Color(0xFF38BDF8);
        iconColor = const Color(0xFF38BDF8);
        break;
      default:
        icon = Icons.music_note_rounded;
        chipColor = const Color(0xFFEC4899);
        iconColor = const Color(0xFFEC4899);
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: chipColor.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: chipColor.withValues(alpha: 0.3), width: 1),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          AdaptiveIcon(icon, size: 13, color: iconColor),
          const SizedBox(width: 5),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 180),
            child: Text(
              value,
              style: TextStyle(
                color: colors.text,
                fontSize: 12,
                fontWeight: FontWeight.w500,
              ),
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildQuotedPostCard(
    BuildContext context,
    RepostInfo repostInfo,
    AppColors colors,
    Color textColor,
    Color subtextColor,
  ) {
    final images = _currentPost.imageUrls.isNotEmpty
        ? _currentPost.imageUrls.where((u) => !UrlHelper.isVideoUrl(u)).toList()
        : <String>[
            if (_currentPost.imageUrl != null &&
                !UrlHelper.isVideoUrl(_currentPost.imageUrl!))
              _currentPost.imageUrl!
          ];
    return QuotedResponseCard(
      colors: colors,
      author: repostInfo.originalAuthor,
      content: repostInfo.originalContent,
      isPoll: repostInfo.isPoll,
      onOpen: repostInfo.originalPostId == null
          ? null
          : () => Navigator.push(
              context,
              MaterialPageRoute(
                  builder: (_) => PostThreadScreen(
                      postId: repostInfo.originalPostId!,
                      currentUser: widget.currentUser))),
      media: images.isEmpty
          ? null
          : SizedBox(
              height: 220,
              child: Stack(alignment: Alignment.bottomRight, children: [
                PageView.builder(
                  itemCount: images.length,
                  onPageChanged: (i) =>
                      setState(() => _currentCarouselIndex = i),
                  itemBuilder: (_, i) => Semantics(
                    label:
                        'Imagen ${i + 1} de ${images.length} de la publicación original',
                    button: true,
                    child: GestureDetector(
                      onTap: () => _showImageViewer(context, images[i]),
                      child: CachedNetworkImage(
                        imageUrl: UrlHelper.thumbnailUrl(images[i],
                            width: _feedImageDecodeWidth(context)),
                        width: double.infinity,
                        height: 220,
                        fit: BoxFit.contain,
                        memCacheWidth: _feedImageDecodeWidth(context),
                        placeholder: (_, __) => Center(
                            child: CircularProgressIndicator(
                                strokeWidth: 2, color: colors.primary)),
                        errorWidget: (_, __, ___) => Center(
                            child: Text('No se pudo cargar la imagen',
                                style: TextStyle(color: colors.subtext))),
                      ),
                    ),
                  ),
                ),
                if (images.length > 1)
                  Padding(
                      padding: const EdgeInsets.all(10),
                      child: DecoratedBox(
                          decoration: BoxDecoration(
                              color: Colors.black87,
                              borderRadius: BorderRadius.circular(8)),
                          child: Padding(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 8, vertical: 4),
                              child: Text(
                                  '${_currentCarouselIndex + 1}/${images.length}',
                                  style: const TextStyle(
                                      color: Colors.white, fontSize: 12))))),
              ]),
            ),
    );
  }

  Widget _buildFestiveCardBg(String bgUrl, String text) {
    return Container(
      width: double.infinity,
      constraints: const BoxConstraints(minHeight: 165),
      margin: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        image: DecorationImage(
          image: CachedNetworkImageProvider(UrlHelper.fixMediaUrl(bgUrl)),
          fit: BoxFit.cover,
        ),
        border:
            Border.all(color: Colors.white.withValues(alpha: 0.35), width: 1.8),
      ),
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(22),
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              Colors.black.withValues(alpha: 0.32),
              Colors.black.withValues(alpha: 0.65)
            ],
          ),
        ),
        padding: const EdgeInsets.all(20),
        child: Center(
          child: Text(
            text,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 18,
              fontWeight: FontWeight.w800,
              shadows: [Shadow(color: Colors.black87, blurRadius: 4)],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildThemedCard(PostCardTheme theme, String text) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.16),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(20),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 185),
          child: Stack(
            alignment: Alignment.center,
            children: [
              Positioned.fill(
                child: theme.buildBackground(scrimOpacity: 0.30),
              ),
              Positioned.fill(
                child: IgnorePointer(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.14),
                        width: 1,
                      ),
                    ),
                  ),
                ),
              ),
              Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 24, vertical: 28),
                child: Text(
                  text,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: theme.textColor,
                    fontSize: 19,
                    fontWeight: FontWeight.w700,
                    height: 1.32,
                    letterSpacing: -0.2,
                    shadows: [
                      Shadow(
                        color: Colors.black.withValues(alpha: 0.48),
                        blurRadius: 10,
                        offset: const Offset(0, 2),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildPostFormattedText(
    BuildContext context,
    String text,
    Color textColor,
    AppColors colors,
  ) {
    final codeRegex = RegExp(r'```(?:(\w+)\n)?([\s\S]*?)```');
    final matches = codeRegex.allMatches(text);

    final postTextStyle = TextStyle(
      fontSize: widget.fullWidth ? 17 : 15.5,
      color: textColor,
      height: 1.45,
      fontWeight: FontWeight.w400,
      letterSpacing: 0.15,
    );
    final highlightStyle = TextStyle(
      color: colors.primary,
      fontWeight: FontWeight.w700,
      fontSize: widget.fullWidth ? 17 : 15.5,
    );

    if (matches.isEmpty) {
      return RichText(
        textScaler: MediaQuery.textScalerOf(context),
        text: TextSpan(
          style: postTextStyle,
          children: parseRichText(
            text,
            baseStyle: postTextStyle,
            highlightStyle: highlightStyle,
            onHashtag: (tag) {
              if (tag.isEmpty) return;
              Navigator.push(
                context,
                MaterialPageRoute(
                    builder: (_) =>
                        SearchScreen(initialQuery: '#$tag', initialTab: 2)),
              );
            },
            onMention: (username) {
              if (username.isEmpty) return;
              Navigator.push(
                context,
                MaterialPageRoute(
                    builder: (_) =>
                        ProfileScreen(userId: null, initialUsername: username)),
              );
            },
          ),
        ),
      );
    }

    final widgets = <Widget>[];
    int lastEnd = 0;
    for (final match in matches) {
      if (match.start > lastEnd) {
        final regularPart = text.substring(lastEnd, match.start).trim();
        if (regularPart.isNotEmpty) {
          widgets.add(
            RichText(
              text: TextSpan(
                style: postTextStyle,
                children: parseRichText(
                  regularPart,
                  baseStyle: postTextStyle,
                  highlightStyle: highlightStyle,
                  onHashtag: (tag) => Navigator.push(
                      context,
                      MaterialPageRoute(
                          builder: (_) => SearchScreen(
                              initialQuery: '#$tag', initialTab: 2))),
                  onMention: (username) => Navigator.push(
                      context,
                      MaterialPageRoute(
                          builder: (_) => ProfileScreen(
                              userId: null, initialUsername: username))),
                ),
              ),
            ),
          );
        }
      }
      final lang = match.group(1) ?? 'code';
      final code = match.group(2)?.trim() ?? '';
      widgets.add(
        Container(
          margin: const EdgeInsets.symmetric(vertical: 4),
          decoration: BoxDecoration(
            color: const Color(0xFF0F172A),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: const Color(0xFF334155)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: const BoxDecoration(
                  color: Color(0xFF1E293B),
                  borderRadius: BorderRadius.vertical(top: Radius.circular(13)),
                ),
                child: Text(lang.toUpperCase(),
                    style: const TextStyle(
                        color: Colors.white70,
                        fontSize: 11,
                        fontWeight: FontWeight.bold)),
              ),
              Padding(
                padding: const EdgeInsets.all(12),
                child: SelectableText(
                  code,
                  style: const TextStyle(
                      color: Color(0xFFE2E8F0),
                      fontFamily: 'monospace',
                      fontSize: 13),
                ),
              ),
            ],
          ),
        ),
      );
      lastEnd = match.end;
    }
    return Column(
        crossAxisAlignment: CrossAxisAlignment.start, children: widgets);
  }
}

class _ActionBtn extends StatefulWidget {
  final IconData icon;
  final Color color;
  final String label;
  final String? tooltip;
  final VoidCallback onTap;

  const _ActionBtn({
    required this.icon,
    required this.color,
    required this.label,
    this.tooltip,
    required this.onTap,
  });

  @override
  State<_ActionBtn> createState() => _ActionBtnState();
}

class _ActionBtnState extends State<_ActionBtn>
    with SingleTickerProviderStateMixin {
  late AnimationController _ctrl;
  late Animation<double> _scale;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 180));
    _scale = TweenSequence<double>([
      TweenSequenceItem(
          tween: Tween<double>(begin: 1.0, end: 0.85)
              .chain(CurveTween(curve: Curves.easeIn)),
          weight: 40),
      TweenSequenceItem(
          tween: Tween<double>(begin: 0.85, end: 1.0)
              .chain(CurveTween(curve: Curves.easeOutBack)),
          weight: 60),
    ]).animate(_ctrl);
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  void _onTap() {
    HapticFeedback.selectionClick();
    _ctrl.forward(from: 0.0);
    widget.onTap();
  }

  @override
  Widget build(BuildContext context) {
    final semanticLabel = widget.tooltip ?? widget.label;
    return Tooltip(
      message: semanticLabel,
      child: Semantics(
        button: true,
        label: semanticLabel,
        child: InkWell(
          onTap: _onTap,
          borderRadius: BorderRadius.circular(AppTheme.radiusRound),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
            child: Center(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 6),
                child: ScaleTransition(
                  scale: _scale,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      AdaptiveIcon(widget.icon, color: widget.color, size: 20),
                      if (widget.label.isNotEmpty) ...[
                        const SizedBox(width: 4),
                        Text(widget.label,
                            style: TextStyle(
                                color: widget.color,
                                fontSize: 12,
                                fontWeight: FontWeight.w600)),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _LikeActionBtn extends StatefulWidget {
  final bool liked;
  final String label;
  final VoidCallback onTap;

  const _LikeActionBtn({
    required this.liked,
    required this.label,
    required this.onTap,
  });

  @override
  State<_LikeActionBtn> createState() => _LikeActionBtnState();
}

class _LikeActionBtnState extends State<_LikeActionBtn>
    with SingleTickerProviderStateMixin {
  late AnimationController _ctrl;
  late Animation<double> _scale;

  @override
  void initState() {
    super.initState();
    final dur = PerformanceService.instance.animNormal;
    _ctrl = AnimationController(
        vsync: this,
        duration:
            dur == Duration.zero ? const Duration(milliseconds: 340) : dur);
    _scale = TweenSequence<double>([
      TweenSequenceItem(
          tween: Tween<double>(begin: 1.0, end: 0.78)
              .chain(CurveTween(curve: Curves.easeIn)),
          weight: 25),
      TweenSequenceItem(
          tween: Tween<double>(begin: 0.78, end: 1.28)
              .chain(CurveTween(curve: Curves.elasticOut)),
          weight: 50),
      TweenSequenceItem(
          tween: Tween<double>(begin: 1.28, end: 1.0)
              .chain(CurveTween(curve: Curves.easeOutCubic)),
          weight: 25),
    ]).animate(_ctrl);
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  void _handleTap() {
    HapticFeedback.mediumImpact();
    _ctrl.forward(from: 0.0);
    widget.onTap();
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final color = widget.liked ? colors.primary : colors.subtext;
    final label = widget.liked ? 'Quitar me gusta' : 'Me gusta';
    return Tooltip(
      message: label,
      child: Semantics(
        button: true,
        label: '$label, ${widget.label}',
        child: InkWell(
          onTap: _handleTap,
          borderRadius: BorderRadius.circular(20),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
            child: Center(
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                decoration: BoxDecoration(
                  color: widget.liked
                      ? colors.primary.withValues(alpha: 0.12)
                      : Colors.transparent,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    ScaleTransition(
                      scale: _scale,
                      child: AdaptiveIcon(
                          widget.liked
                              ? Icons.favorite_rounded
                              : Icons.favorite_border_rounded,
                          color: color,
                          size: 20),
                    ),
                    const SizedBox(width: 4),
                    Text(widget.label,
                        style: TextStyle(
                            color: color,
                            fontSize: 12,
                            fontWeight: FontWeight.w700)),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _BookmarkActionBtn extends StatefulWidget {
  final String postId;
  const _BookmarkActionBtn({required this.postId});

  @override
  State<_BookmarkActionBtn> createState() => _BookmarkActionBtnState();
}

class _BookmarkActionBtnState extends State<_BookmarkActionBtn>
    with SingleTickerProviderStateMixin {
  bool _isBookmarked = false;
  bool _loading = false;
  late AnimationController _ctrl;
  late Animation<double> _scale;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 300));
    _scale = TweenSequence<double>([
      TweenSequenceItem(
          tween: Tween<double>(begin: 1.0, end: 0.75)
              .chain(CurveTween(curve: Curves.easeIn)),
          weight: 30),
      TweenSequenceItem(
          tween: Tween<double>(begin: 0.75, end: 1.2)
              .chain(CurveTween(curve: Curves.easeOutBack)),
          weight: 45),
      TweenSequenceItem(
          tween: Tween<double>(begin: 1.2, end: 1.0)
              .chain(CurveTween(curve: Curves.easeOut)),
          weight: 25),
    ]).animate(_ctrl);
    _check();
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  Future<void> _check() async {
    try {
      final b = await ApiService.isBookmarked(widget.postId);
      if (mounted) setState(() => _isBookmarked = b);
    } catch (_) {}
  }

  Future<void> _toggle() async {
    if (_loading) return;
    HapticFeedback.selectionClick();
    _ctrl.forward(from: 0.0);
    final previousState = _isBookmarked;
    setState(() {
      _loading = true;
      _isBookmarked = !_isBookmarked;
    });
    try {
      final res = await ApiService.toggleBookmark(widget.postId);
      if (mounted) setState(() => _isBookmarked = res);
    } catch (error) {
      if (mounted) {
        setState(() => _isBookmarked = previousState);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(error.toString().replaceFirst('Exception: ', '')),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final color = _isBookmarked ? colors.primary : colors.subtext;
    final label = _isBookmarked ? 'Quitar de guardados' : 'Guardar publicación';
    return Tooltip(
      message: label,
      child: Semantics(
        button: true,
        label: label,
        child: InkWell(
          onTap: _toggle,
          borderRadius: BorderRadius.circular(AppTheme.radiusRound),
          child: SizedBox(
            width: 44,
            height: 44,
            child: Center(
              child: ScaleTransition(
                scale: _scale,
                child: AdaptiveIcon(
                    _isBookmarked
                        ? Icons.bookmark_rounded
                        : Icons.bookmark_border_rounded,
                    color: color,
                    size: 20),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
