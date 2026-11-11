import 'dart:async';
import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../models/post/post_card_theme.dart';
import '../../models/user/user_model.dart';
import '../../services/api/api_service.dart';
import '../../services/auth/auth_service.dart';
import '../../services/system/performance_service.dart';
import '../../theme/app_theme.dart';
import '../../utils/url_helper.dart';
import '../../services/offline/bluetooth_offline_service.dart';
import '../dialogs/card_image_cropper_dialog.dart';
// --- Sub-módulos extraídos del create post ---
import 'create_post/constants/create_post_constants.dart';
import 'create_post/components/character_ring.dart';
import 'create_post/dialogs/location_dialog.dart';
import 'create_post/dialogs/music_dialog.dart';
import 'create_post/dialogs/code_snippet_dialog.dart';
import 'create_post/dialogs/feelings_picker_sheet.dart';
import 'create_post/dialogs/sticker_picker_sheet.dart';
import 'create_post/dialogs/festive_card_picker_sheet.dart';
import 'create_post/dialogs/creative_tools_sheet.dart';

class _ImageUploadResult {
  final String? url;
  final Object? error;

  const _ImageUploadResult({this.url, this.error});
}

class CreatePostBottomSheet extends StatefulWidget {
  final VoidCallback? onPosted;
  final UserModel? currentUser;
  final bool initialIsAnonymous;
  final String? communityId;
  final String? communityName;
  const CreatePostBottomSheet({
    super.key,
    this.onPosted,
    this.currentUser,
    this.initialIsAnonymous = false,
    this.communityId,
    this.communityName,
  });

  @override
  State<CreatePostBottomSheet> createState() => _CreatePostBottomSheetState();
}

class _CreatePostBottomSheetState extends State<CreatePostBottomSheet>
    with SingleTickerProviderStateMixin {
  String? _requestId;
  String? _requestFingerprint;
  static const _draftKeyPrefix = 'kirux_post_draft_v1_';
  Timer? _draftSaveTimer;
  bool _restoringDraft = false;
  bool _draftSaved = false;
  String _postingStatus = '';

  final TextEditingController _controller = TextEditingController();
  bool _isAnonymous = false;
  bool _showInFeed = true;
  XFile? _imageFile;
  Uint8List? _imageBytes;
  List<XFile> _imageFiles = [];
  List<Uint8List> _imageBytesList = [];
  XFile? _videoFile;
  String? _videoName;
  final ImagePicker _picker = ImagePicker();
  bool _isPosting = false;
  List<UserModel> _mentionSuggestions = [];
  List<String> _hashtagSuggestions = [];
  List<String> _hashtagCatalog = _popularTags;
  String? _activeSuggestionToken;
  Timer? _mentionDebounce;

  int _currentTabIndex = 0;

  bool _showPollCreator = false;
  final TextEditingController _pollQuestionController = TextEditingController();
  final List<TextEditingController> _pollOptionControllers = [
    TextEditingController(),
    TextEditingController(),
  ];
  String _pollDuration = '24 horas';
  final List<String> _pollDurations = [
    '1 hora',
    '24 horas',
    '3 días',
    '7 días',
    'Permanente'
  ];

  String? _selectedFeeling;

  String? _selectedLocation;
  String? _selectedMusic;

  PostCardTheme? _selectedCardTheme;

  Uint8List? _customCardImageBytes;

  UserModel? _currentUser;
  bool _showThemeStrip = false;
  String? _selectedStickerUrl;

  // Constantes movidas a create_post/constants/create_post_constants.dart

  late AnimationController _animCtrl;
  late Animation<double> _fadeAnim;
  late Animation<Offset> _slideAnim;

  static const int _maxChars = CreatePostConstants.maxChars;

  static const List<String> _popularTags = CreatePostConstants.popularTags;

  static const List<String> _quickEmojis = CreatePostConstants.quickEmojis;

  @override
  void initState() {
    super.initState();
    _currentUser = widget.currentUser;
    if (_currentUser == null) {
      _loadCurrentUser();
    }
    _isAnonymous = widget.initialIsAnonymous;
    unawaited(_restoreDraft());
    unawaited(_loadTrendingHashtags());

    _controller.addListener(_onInputChanged);
    _pollQuestionController.addListener(_onInputChanged);
    for (final c in _pollOptionControllers) {
      c.addListener(_onInputChanged);
    }

    final dur = PerformanceService.instance.animNormal;
    _animCtrl = AnimationController(
      vsync: this,
      duration: dur == Duration.zero ? const Duration(milliseconds: 1) : dur,
    );
    _fadeAnim = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _animCtrl, curve: Curves.easeOut),
    );
    _slideAnim = Tween<Offset>(
      begin: const Offset(0, 0.1),
      end: Offset.zero,
    ).animate(CurvedAnimation(parent: _animCtrl, curve: Curves.easeOutCubic));
    _animCtrl.forward();
  }

  void _onInputChanged() {
    if (mounted) setState(() {});
    _scheduleDraftSave();
    final text = _controller.text;
    final selection = _controller.selection;
    if (selection.baseOffset > 0 && selection.baseOffset <= text.length) {
      final textBefore = text.substring(0, selection.baseOffset);
      final match =
          RegExp(r'(^|\s)([@#])([a-zA-Z0-9_\.]{0,20})$').firstMatch(textBefore);
      if (match != null && match.group(2) == '#') {
        _mentionDebounce?.cancel();
        final query = (match.group(3) ?? '').toLowerCase();
        final tags = _hashtagCatalog
            .where((tag) => tag
                .replaceFirst(RegExp(r'^#'), '')
                .toLowerCase()
                .startsWith(query))
            .take(5)
            .toList();
        if (_activeSuggestionToken != '#$query' ||
            _hashtagSuggestions.join('|') != tags.join('|') ||
            _mentionSuggestions.isNotEmpty) {
          setState(() {
            _activeSuggestionToken = '#$query';
            _hashtagSuggestions = tags;
            _mentionSuggestions = [];
          });
        }
      } else if (match != null && match.group(2) == '@') {
        final query = match.group(3) ?? '';
        if (_activeSuggestionToken != '@$query' ||
            _hashtagSuggestions.isNotEmpty) {
          _activeSuggestionToken = '@$query';
          _mentionSuggestions = [];
          _hashtagSuggestions = [];
        }
        _mentionDebounce?.cancel();
        _mentionDebounce = Timer(const Duration(milliseconds: 250), () async {
          try {
            final results = query.isEmpty
                ? await ApiService.getSuggestedUsers()
                : await ApiService.searchUsers(query);
            if (mounted && _activeSuggestionToken == '@$query') {
              setState(() {
                _mentionSuggestions = results.take(5).toList();
                _hashtagSuggestions = [];
              });
            }
          } catch (_) {}
        });
      } else {
        _clearInputSuggestions();
      }
    } else {
      _clearInputSuggestions();
    }
  }

  Future<void> _loadTrendingHashtags() async {
    try {
      final trending = await ApiService.getTrendingHashtags();
      final tags = trending
          .map((item) => (item['hashtag'] ?? item['tag'] ?? item['name'] ?? '')
              .toString()
              .trim())
          .where((tag) => tag.isNotEmpty)
          .map((tag) => tag.startsWith('#') ? tag : '#$tag');
      final merged = <String>{..._popularTags, ...tags}.toList(growable: false);
      if (!mounted || merged.join('|') == _hashtagCatalog.join('|')) return;
      setState(() {
        _hashtagCatalog = merged;
        final token = _activeSuggestionToken;
        if (token != null && token.startsWith('#')) {
          final query = token.substring(1).toLowerCase();
          _hashtagSuggestions = _hashtagCatalog
              .where((tag) => tag
                  .replaceFirst(RegExp(r'^#'), '')
                  .toLowerCase()
                  .startsWith(query))
              .take(5)
              .toList();
        }
      });
    } catch (_) {}
  }

  void _clearInputSuggestions() {
    _mentionDebounce?.cancel();
    _activeSuggestionToken = null;
    if (_mentionSuggestions.isNotEmpty || _hashtagSuggestions.isNotEmpty) {
      setState(() {
        _mentionSuggestions = [];
        _hashtagSuggestions = [];
      });
    }
  }

  String? _draftKey(String userId) =>
      '$_draftKeyPrefix${userId}_${widget.communityId ?? 'feed'}';

  Future<void> _restoreDraft() async {
    try {
      final uid = await AuthService.getCurrentUserId();
      if (uid == null) return;
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_draftKey(uid)!);
      if (raw == null || raw.isEmpty || !mounted) return;
      final draft = Map<String, dynamic>.from(jsonDecode(raw) as Map);
      _restoringDraft = true;
      _controller.text = draft['text']?.toString() ?? '';
      _isAnonymous = draft['anonymous'] == true;
      _showInFeed = draft['showInFeed'] != false;
      _showPollCreator = draft['hasPoll'] == true;
      _pollDuration = draft['pollDuration']?.toString() ?? '24 horas';
      _pollQuestionController.text = draft['pollQuestion']?.toString() ?? '';
      final options = draft['pollOptions'];
      if (options is List) {
        for (var i = 0; i < _pollOptionControllers.length; i++) {
          _pollOptionControllers[i].text =
              i < options.length ? options[i].toString() : '';
        }
      }
      _selectedFeeling = draft['feeling']?.toString();
      _selectedLocation = draft['location']?.toString();
      _selectedMusic = draft['music']?.toString();
      _restoringDraft = false;
      _draftSaved = true;
      if (mounted) setState(() {});
    } catch (_) {
      _restoringDraft = false;
    }
  }

  void _scheduleDraftSave() {
    if (_restoringDraft || _isPosting) return;
    _draftSaveTimer?.cancel();
    _draftSaveTimer = Timer(const Duration(milliseconds: 650), () {
      unawaited(_persistDraft());
    });
  }

  Future<void> _persistDraft() async {
    final hasContent = _controller.text.trim().isNotEmpty ||
        _showPollCreator ||
        _selectedFeeling != null ||
        _selectedLocation != null ||
        _selectedMusic != null;
    final snapshot = jsonEncode({
      'text': _controller.text,
      'anonymous': _isAnonymous,
      'showInFeed': _showInFeed,
      'hasPoll': _showPollCreator,
      'pollDuration': _pollDuration,
      'pollQuestion': _pollQuestionController.text,
      'pollOptions': _pollOptionControllers.map((c) => c.text).toList(),
      'feeling': _selectedFeeling,
      'location': _selectedLocation,
      'music': _selectedMusic,
      'savedAt': DateTime.now().toIso8601String(),
    });
    try {
      final uid = await AuthService.getCurrentUserId();
      if (uid == null) return;
      final prefs = await SharedPreferences.getInstance();
      final key = _draftKey(uid)!;
      if (!hasContent) {
        await prefs.remove(key);
        if (mounted && _draftSaved) setState(() => _draftSaved = false);
        return;
      }
      await prefs.setString(key, snapshot);
      if (mounted && !_draftSaved) setState(() => _draftSaved = true);
    } catch (_) {}
  }

  Future<void> _clearPersistedDraft() async {
    _draftSaveTimer?.cancel();
    final uid = await AuthService.getCurrentUserId();
    if (uid == null) return;
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_draftKey(uid)!);
  }

  void _selectMention(UserModel user) {
    final text = _controller.text;
    final selection = _controller.selection;
    final offset =
        selection.baseOffset > 0 ? selection.baseOffset : text.length;
    final textBefore = text.substring(0, offset);
    final textAfter = text.substring(offset);
    final match = RegExp(r'@([a-zA-Z0-9_\.]{0,20})$').firstMatch(textBefore);
    if (match != null) {
      final replacedBefore =
          '${textBefore.substring(0, match.start)}@${user.username} ';
      _controller.text = replacedBefore + textAfter;
      _controller.selection =
          TextSelection.collapsed(offset: replacedBefore.length);
    }
    setState(() {
      _mentionSuggestions = [];
      _hashtagSuggestions = [];
      _activeSuggestionToken = null;
    });
  }

  void _selectHashtag(String tag) {
    final text = _controller.text;
    final selection = _controller.selection;
    final offset =
        selection.baseOffset > 0 ? selection.baseOffset : text.length;
    final textBefore = text.substring(0, offset);
    final textAfter = text.substring(offset);
    final match =
        RegExp(r'(^|\s)#([a-zA-Z0-9_\.]{0,20})$').firstMatch(textBefore);
    if (match != null) {
      final label = tag.startsWith('#') ? tag : '#$tag';
      final replacedBefore =
          '${textBefore.substring(0, match.start)}${match.group(1)}$label ';
      _controller.value = TextEditingValue(
        text: replacedBefore + textAfter,
        selection: TextSelection.collapsed(offset: replacedBefore.length),
      );
    }
    setState(() {
      _mentionSuggestions = [];
      _hashtagSuggestions = [];
      _activeSuggestionToken = null;
    });
  }

  @override
  void dispose() {
    _mentionDebounce?.cancel();
    _draftSaveTimer?.cancel();
    _controller.removeListener(_onInputChanged);
    _pollQuestionController.removeListener(_onInputChanged);
    for (final c in _pollOptionControllers) {
      c.removeListener(_onInputChanged);
      c.dispose();
    }
    unawaited(_persistDraft());
    _controller.dispose();
    _pollQuestionController.dispose();
    _animCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadCurrentUser() async {
    try {
      final uid = await AuthService.getCurrentUserId();
      if (uid != null && mounted) {
        final user = await ApiService.getProfile(uid);
        if (mounted) {
          setState(() {
            _currentUser = user;
          });
        }
      }
    } catch (_) {}
  }

  Future<void> _pickImage(ImageSource source) async {
    HapticFeedback.selectionClick();
    if (source == ImageSource.gallery) {
      try {
        final pickedList = await _picker.pickMultiImage(
          imageQuality: 80,
          maxWidth: 1400,
        );
        if (pickedList.isEmpty || !mounted) return;
        if (pickedList.length > 5) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text(
                  'Puedes añadir hasta 5 imágenes; se usarán las primeras 5.'),
            ),
          );
        }
        final toAdd = pickedList.take(5).toList();
        final bytesList = <Uint8List>[];
        for (final f in toAdd) {
          bytesList.add(await f.readAsBytes());
        }
        if (!mounted) return;
        setState(() {
          _imageFiles = toAdd;
          _imageBytesList = bytesList;
          _imageFile = toAdd.first;
          _imageBytes = bytesList.first;
          _selectedCardTheme = null;
          _customCardImageBytes = null;
        });
        return;
      } catch (_) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('No se pudieron abrir las imágenes.')),
          );
        }
        return;
      }
    }
    final picked = await _picker.pickImage(
      source: source,
      imageQuality: 80,
      maxWidth: 1400,
    );
    if (picked != null && mounted) {
      final bytes = await picked.readAsBytes();
      if (!mounted) return;
      setState(() {
        _imageFiles = [picked];
        _imageBytesList = [bytes];
        _imageFile = picked;
        _imageBytes = bytes;
        _selectedCardTheme = null;
        _customCardImageBytes = null;
        _videoFile = null;
        _videoName = null;
      });
    }
  }

  Future<void> _pickVideo([ImageSource source = ImageSource.gallery]) async {
    HapticFeedback.selectionClick();
    try {
      final picked = await _picker.pickVideo(
        source: source,
        maxDuration: const Duration(minutes: 5),
      );
      if (picked != null) {
        final name = picked.name.isNotEmpty
            ? picked.name
            : picked.path.split('/').last.split('\\').last;
        setState(() {
          _videoFile = picked;
          _videoName = name;
          _imageFiles = [];
          _imageBytesList = [];
          _imageFile = null;
          _imageBytes = null;
          _selectedCardTheme = null;
          _customCardImageBytes = null;
        });
      }
    } catch (e) {
      debugPrint('Error picking video: $e');
    }
  }

  Future<void> _pickCustomCardImage(ImageSource source) async {
    HapticFeedback.selectionClick();
    final picked = await _picker.pickImage(
      source: source,
      imageQuality: 90,
      maxWidth: 2000,
    );
    if (picked != null && mounted) {
      final bytes = await picked.readAsBytes();
      if (!mounted) return;
      final cropped = await CardImageCropperDialog.show(
        context,
        imageBytes: bytes,
        sampleText: _controller.text,
      );
      if (cropped != null && mounted) {
        setState(() {
          _customCardImageBytes = cropped;
          _selectedCardTheme = null;
          _imageFile = null;
          _imageBytes = null;
        });
      }
    }
  }

  // ─── Creative Tools Dropdown ─────────────────────────────────────────────
  // Delegado a: create_post/dialogs/creative_tools_sheet.dart
  void _showCreativeToolsDropdown() {
    showCreatePostCreativeToolsSheet(
      context,
      isCustomCardActive: _customCardImageBytes != null,
      selectedCardTheme: _selectedCardTheme,
      isAnonymous: _isAnonymous,
      hasImage: _imageFile != null,
      selectedStickerUrl: _selectedStickerUrl,
      showPollCreator: _showPollCreator,
      selectedFeeling: _selectedFeeling,
      selectedLocation: _selectedLocation,
      selectedMusic: _selectedMusic,
      onClearCustomCard: () => setState(() => _customCardImageBytes = null),
      onClearCardTheme: () => setState(() => _selectedCardTheme = null),
      onClearFeeling: () {
        setState(() => _selectedFeeling = null);
        _scheduleDraftSave();
      },
      onClearLocation: () {
        setState(() => _selectedLocation = null);
        _scheduleDraftSave();
      },
      onClearMusic: () {
        setState(() => _selectedMusic = null);
        _scheduleDraftSave();
      },
      onClearPoll: () {
        setState(() => _showPollCreator = false);
        _scheduleDraftSave();
      },
      onClearImage: () => setState(() {
        _imageFile = null;
        _imageBytes = null;
      }),
      onClearSticker: () => setState(() => _selectedStickerUrl = null),
      onOpenFestiveCardPicker: _showFestiveCardPicker,
      onToggleAnonymous: () {
        setState(() => _isAnonymous = !_isAnonymous);
        _scheduleDraftSave();
      },
      onPickImage: _pickImage,
      onOpenStickerPicker: _showStickerPicker,
      onTogglePoll: () {
        setState(() => _showPollCreator = !_showPollCreator);
        _scheduleDraftSave();
      },
      onOpenCodeSnippet: _showCodeSnippetDialog,
      onOpenFeelingsPicker: _showFeelingsPicker,
      onOpenLocationDialog: _showLocationDialog,
      onOpenMusicDialog: _showMusicDialog,
    );
  }

  // ─── Festive Card Picker ──────────────────────────────────────────────────
  // Delegado a: create_post/dialogs/festive_card_picker_sheet.dart
  void _showFestiveCardPicker() {
    showCreatePostFestiveCardPicker(
      context,
      currentTheme: _selectedCardTheme,
      customCardImageBytes: _customCardImageBytes,
      previewText: _controller.text,
      onThemeSelected: (theme) {
        setState(() {
          _selectedCardTheme = theme;
          _customCardImageBytes = null;
          _imageFile = null;
          _imageBytes = null;
        });
      },
      onPickCustomImage: () => _pickCustomCardImage(ImageSource.gallery),
      onClearTheme: () => setState(() {
        _selectedCardTheme = null;
        _customCardImageBytes = null;
      }),
    );
  }

  // ─── Sticker Picker ───────────────────────────────────────────────────────
  // Delegado a: create_post/dialogs/sticker_picker_sheet.dart
  void _showStickerPicker() {
    showCreatePostStickerPicker(context, currentStickerUrl: _selectedStickerUrl)
        .then((result) {
      if (result != null) {
        setState(() => _selectedStickerUrl = result.isEmpty ? null : result);
      }
    });
  }

  // ─── Feelings Picker ──────────────────────────────────────────────────────
  // Delegado a: create_post/dialogs/feelings_picker_sheet.dart
  void _showFeelingsPicker() {
    showCreatePostFeelingsPicker(context, currentFeeling: _selectedFeeling)
        .then((result) {
      if (result != null) {
        setState(() => _selectedFeeling = result.isEmpty ? null : result);
        _scheduleDraftSave();
      }
    });
  }

  // ─── Location Dialog ──────────────────────────────────────────────────────
  // Delegado a: create_post/dialogs/location_dialog.dart
  void _showLocationDialog() {
    showCreatePostLocationDialog(context, currentLocation: _selectedLocation)
        .then((result) {
      if (result != null) {
        setState(() => _selectedLocation = result.isEmpty ? null : result);
        _scheduleDraftSave();
      }
    });
  }

  // ─── Music Dialog ─────────────────────────────────────────────────────────
  // Delegado a: create_post/dialogs/music_dialog.dart
  void _showMusicDialog() {
    showCreatePostMusicDialog(context, currentMusic: _selectedMusic)
        .then((result) {
      if (result != null) {
        setState(() => _selectedMusic = result.isEmpty ? null : result);
        _scheduleDraftSave();
      }
    });
  }

  // ─── Code Snippet Dialog ──────────────────────────────────────────────────
  // Delegado a: create_post/dialogs/code_snippet_dialog.dart
  void _showCodeSnippetDialog() {
    showCreatePostCodeSnippetDialog(context).then((snippet) {
      if (snippet != null && snippet.isNotEmpty) {
        _insertText(snippet);
      }
    });
  }

  void _addPollOption() {
    if (_pollOptionControllers.length < 4) {
      HapticFeedback.lightImpact();
      final c = TextEditingController();
      c.addListener(_onInputChanged);
      setState(() {
        _pollOptionControllers.add(c);
      });
    }
  }

  void _removePollOption(int index) {
    if (_pollOptionControllers.length > 2) {
      HapticFeedback.lightImpact();
      final c = _pollOptionControllers.removeAt(index);
      c.removeListener(_onInputChanged);
      c.dispose();
      setState(() {});
    }
  }

  void _insertText(String textToInsert) {
    HapticFeedback.selectionClick();
    final text = _controller.text;
    final selection = _controller.selection;
    if (selection.start >= 0 && selection.end >= 0) {
      final newText =
          text.replaceRange(selection.start, selection.end, '$textToInsert ');
      _controller.value = TextEditingValue(
        text: newText,
        selection: TextSelection.collapsed(
            offset: selection.start + textToInsert.length + 1),
      );
    } else {
      _controller.text = '$text $textToInsert ';
    }
    setState(() {});
  }

  Future<void> _publish() async {
    if (_isPosting) return;

    final content = _controller.text.trim();
    final hasImage = _imageFile != null || _imageFiles.isNotEmpty;
    final hasVideo = _videoFile != null;
    final hasPoll = _showPollCreator;

    if (content.isEmpty &&
        !hasImage &&
        !hasVideo &&
        !hasPoll &&
        _customCardImageBytes == null &&
        _selectedCardTheme == null &&
        _selectedStickerUrl == null) {
      return;
    }

    if (content.length > _maxChars) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text('Máximo $_maxChars caracteres permitidos'),
          backgroundColor: AppTheme.errorColor,
          behavior: SnackBarBehavior.floating,
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        ),
      );
      return;
    }

    String? pollQuestion;
    List<String>? pollOptions;
    if (_showPollCreator) {
      pollQuestion = _pollQuestionController.text.trim().isNotEmpty
          ? _pollQuestionController.text.trim()
          : (content.isNotEmpty ? content : 'Encuesta');
      pollOptions = _pollOptionControllers
          .map((c) => c.text.trim())
          .where((t) => t.isNotEmpty)
          .toList();

      if (pollOptions.length < 2) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Text(
                'La encuesta requiere al menos 2 opciones con texto'),
            backgroundColor: AppTheme.warningColor,
            behavior: SnackBarBehavior.floating,
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          ),
        );
        return;
      }
    }

    String finalContent = content;

    if (_selectedFeeling != null) {
      final feelingPrefix = '[SENTIMIENTO:${_selectedFeeling!}]';
      finalContent = '$feelingPrefix\n$finalContent';
    }

    if (_selectedLocation != null) {
      final locPrefix = '[UBICACION:${_selectedLocation!}]';
      finalContent = '$locPrefix\n$finalContent';
    }

    if (_selectedMusic != null) {
      final musicPrefix = '[MUSICA:${_selectedMusic!}]';
      finalContent = '$musicPrefix\n$finalContent';
    }

    if (_selectedStickerUrl != null) {
      finalContent = '$finalContent\n[STICKER:$_selectedStickerUrl]';
    }

    setState(() {
      _isPosting = true;
      _postingStatus = 'Preparando publicación…';
    });
    HapticFeedback.mediumImpact();

    final authorId = await AuthService.getCurrentUserId();
    if (!mounted) return;
    if (authorId == null) {
      setState(() => _isPosting = false);
      return;
    }
    final fingerprint = jsonEncode([
      authorId,
      finalContent,
      _isAnonymous,
      widget.communityId,
      _showInFeed,
      pollQuestion,
      pollOptions,
      _imageFiles.map((f) => f.path).toList(),
      _imageFile?.path,
      _videoFile?.path
    ]);
    if (fingerprint != _requestFingerprint) {
      _requestId = PendingPost.newRequestId();
      _requestFingerprint = fingerprint;
    }
    final requestId = _requestId!;
    final List<String> uploadedUrls = [];
    String? uploadedVideoUrl;
    bool mediaPrepared = false;
    try {
      if (_imageFiles.isNotEmpty) {
        for (var start = 0; start < _imageFiles.length; start += 3) {
          final batch = _imageFiles.skip(start).take(3).toList();
          final end = start + batch.length;
          if (mounted) {
            setState(() => _postingStatus =
                'Subiendo imágenes ${start + 1}–$end de ${_imageFiles.length}…');
          }
          final results = await Future.wait(batch.map((image) async {
            try {
              final url = await ApiService.uploadImage(image, throwOnError: true);
              return _ImageUploadResult(url: url);
            } catch (error) {
              return _ImageUploadResult(error: error);
            }
          }));
          for (final result in results) {
            if (result.error != null) throw result.error!;
            final url = result.url;
            if (url == null || url.isEmpty) {
              throw Exception('El servidor no devolvió la dirección de una imagen.');
            }
            uploadedUrls.add(url);
          }
        }
      } else if (_imageFile != null) {
        if (mounted) setState(() => _postingStatus = 'Subiendo imagen…');
        final url =
            await ApiService.uploadImage(_imageFile!, throwOnError: true);
        if (url == null || url.isEmpty) {
          throw Exception(
              'No se pudo subir la imagen seleccionada. Verifica tu conexión.');
        }
        uploadedUrls.add(url);
      }
      final String? imageUrl =
          uploadedUrls.isNotEmpty ? uploadedUrls.first : null;

      if (_videoFile != null) {
        if (mounted) setState(() => _postingStatus = 'Subiendo vídeo…');
        uploadedVideoUrl = await ApiService.uploadVideo(
          _videoFile!,
          throwOnError: true,
        );
        if (uploadedVideoUrl == null || uploadedVideoUrl.isEmpty) {
          throw Exception(
              'No se pudo subir el vídeo seleccionado. Verifica tu conexión.');
        }
      }

      if (_customCardImageBytes != null && !hasImage && !hasVideo) {
        final cardBgUrl = await ApiService.uploadImage(
          _customCardImageBytes!,
          throwOnError: true,
        );
        if (cardBgUrl != null && cardBgUrl.isNotEmpty) {
          finalContent = '[CARD_BG:$cardBgUrl]\n$finalContent';
        }
      } else if (_selectedCardTheme != null && !hasImage && !hasVideo) {
        finalContent = '[GRADIENT:${_selectedCardTheme!.id}]\n$finalContent';
      }

      mediaPrepared = true;
      if (mounted) setState(() => _postingStatus = 'Publicando en Kirux…');
      await ApiService.createPost(
        clientRequestId: requestId,
        expectedAuthorId: authorId,
        content: finalContent,
        isAnonymous: _isAnonymous,
        imageUrl: imageUrl,
        imageUrls: uploadedUrls,
        videoUrl: uploadedVideoUrl,
        pollQuestion: pollQuestion,
        pollOptions: pollOptions,
        communityId: widget.communityId,
        showInFeed: _showInFeed,
      );

      _resetComposerAfterSuccessfulPost();
      await _clearPersistedDraft();

      if (mounted) {
        setState(() {
          _isPosting = false;
          _postingStatus = '';
          _draftSaved = false;
        });
        Navigator.of(context).pop(true);
        widget.onPosted?.call();
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isPosting = false;
          _postingStatus = '';
        });
        final cleanMsg = e.toString().replaceAll('Exception: ', '').trim();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(cleanMsg.isNotEmpty
                ? cleanMsg
                : 'Error al publicar. Verifica tu conexión.'),
            backgroundColor: AppColors.of(context).error,
            duration: const Duration(seconds: 4),
            action: SnackBarAction(
              label: 'Reintentar',
              textColor: Colors.white,
              onPressed: () => unawaited(_publish()),
            ),
          ),
        );
        if (mediaPrepared &&
            (e is http.ClientException || e is TimeoutException)) {
          final queued =
              await BluetoothOfflineSyncService.instance.enqueueAndTryBluetooth(
            type: 'post',
            authorId: authorId,
            requestId: requestId,
            payload: {
              'content': finalContent,
              'imageUrls': uploadedUrls,
              'isAnonymous': _isAnonymous,
              'videoUrl': uploadedVideoUrl,
              'pollQuestion': pollQuestion,
              'pollOptions': pollOptions,
              'communityId': widget.communityId,
              'showInFeed': _showInFeed
            },
            target: widget.communityId ?? 'feed',
            context: mounted ? context : null,
          );
          if (queued && mounted) {
            Navigator.of(context).pop(true);
          }
        }
      }
    }
  }

  void _resetComposerAfterSuccessfulPost() {
    _draftSaveTimer?.cancel();
    _restoringDraft = true;
    _controller.clear();
    _pollQuestionController.clear();
    for (final controller in _pollOptionControllers) {
      controller.clear();
    }
    _isAnonymous = widget.initialIsAnonymous;
    _showInFeed = true;
    _imageFile = null;
    _imageBytes = null;
    _imageFiles = [];
    _imageBytesList = [];
    _videoFile = null;
    _videoName = null;
    _showPollCreator = false;
    _pollDuration = '24 horas';
    _selectedFeeling = null;
    _selectedLocation = null;
    _selectedMusic = null;
    _selectedCardTheme = null;
    _customCardImageBytes = null;
    _selectedStickerUrl = null;
    _mentionSuggestions = [];
    _hashtagSuggestions = [];
    _activeSuggestionToken = null;
    _draftSaved = false;
    _restoringDraft = false;
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final remaining = _maxChars - _controller.text.length;
    final isOverLimit = remaining < 0;
    final surfaceColor = colors.cardElevated;
    final textColor = colors.text;

    final canPublish = !_isPosting &&
        !isOverLimit &&
        (_controller.text.trim().isNotEmpty ||
            _imageFile != null ||
            _imageFiles.isNotEmpty ||
            _videoFile != null ||
            _customCardImageBytes != null ||
            _selectedCardTheme != null ||
            _selectedStickerUrl != null ||
            (_showPollCreator &&
                _pollOptionControllers
                        .where((c) => c.text.trim().isNotEmpty)
                        .length >=
                    2));

    return Stack(
      children: [
        FadeTransition(
          opacity: _fadeAnim,
          child: SlideTransition(
            position: _slideAnim,
            child: Padding(
              padding: EdgeInsets.only(
                  bottom: MediaQuery.of(context).viewInsets.bottom),
              child: Container(
                constraints: BoxConstraints(
                  maxHeight: MediaQuery.of(context).size.height * 0.92,
                ),
                padding: const EdgeInsets.fromLTRB(20, 10, 20, 20),
                decoration: BoxDecoration(
                  color: surfaceColor,
                  borderRadius:
                      const BorderRadius.vertical(top: Radius.circular(28)),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.25),
                      blurRadius: 32,
                      offset: const Offset(0, -6),
                    ),
                  ],
                ),
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Center(
                        child: Container(
                          width: 36,
                          height: 4,
                          margin: const EdgeInsets.only(bottom: 12),
                          decoration: BoxDecoration(
                            color: colors.border,
                            borderRadius: BorderRadius.circular(2),
                          ),
                        ),
                      ),
                      _buildAuthorHeader(colors),
                      if (_draftSaved && !_isPosting)
                        Align(
                          alignment: Alignment.centerRight,
                          child: Padding(
                            padding: const EdgeInsets.only(top: 3, bottom: 4),
                            child: Semantics(
                              label: 'Borrador guardado en este dispositivo',
                              child: Text('Borrador guardado',
                                  style: TextStyle(
                                      color: colors.subtext, fontSize: 11)),
                            ),
                          ),
                        ),
                      if (_isPosting) ...[
                        const SizedBox(height: 10),
                        Semantics(
                          liveRegion: true,
                          label: _postingStatus,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              LinearProgressIndicator(
                                minHeight: 3,
                                color: colors.primary,
                                backgroundColor: colors.border,
                              ),
                              const SizedBox(height: 5),
                              Text(_postingStatus,
                                  style: TextStyle(
                                      color: colors.subtext, fontSize: 12)),
                            ],
                          ),
                        ),
                      ],
                      if (widget.communityName != null) ...[
                        const SizedBox(height: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 10, vertical: 5),
                          decoration: BoxDecoration(
                            color: colors.primary.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                                color: colors.primary.withValues(alpha: 0.3)),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.groups_rounded,
                                  size: 16, color: colors.primary),
                              const SizedBox(width: 6),
                              Flexible(
                                child: Text(
                                  'Publicando en: ${widget.communityName}',
                                  style: TextStyle(
                                    color: colors.primary,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                  ),
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                      if (widget.communityId != null) ...[
                        const SizedBox(height: 8),
                        SwitchListTile.adaptive(
                          contentPadding:
                              const EdgeInsets.symmetric(horizontal: 8),
                          dense: true,
                          value: _showInFeed,
                          onChanged: _isPosting
                              ? null
                              : (value) {
                                  setState(() => _showInFeed = value);
                                  _scheduleDraftSave();
                                },
                          title: Text(
                            _showInFeed
                                ? 'Comunidad y feed'
                                : 'Solo en la comunidad',
                            style: TextStyle(
                              color: colors.text,
                              fontWeight: FontWeight.w700,
                              fontSize: 14,
                            ),
                          ),
                          subtitle: Text(
                            _showInFeed
                                ? 'La publicación aparecerá en ambos lugares.'
                                : 'La publicación solo aparecerá aquí.',
                            style:
                                TextStyle(color: colors.subtext, fontSize: 12),
                          ),
                          activeTrackColor: colors.primary,
                        ),
                      ],
                      const SizedBox(height: 10),
                      _buildTabsRow(colors),
                      const SizedBox(height: 10),
                      if (_isAnonymous ||
                          _selectedFeeling != null ||
                          _selectedLocation != null ||
                          _selectedMusic != null ||
                          _selectedStickerUrl != null) ...[
                        _buildActiveAddonsRow(colors),
                        const SizedBox(height: 10),
                      ],
                      if (_currentTabIndex == 0) ...[
                        _buildEditorInput(colors, textColor),
                        _buildThemeSelectorStrip(colors),
                        if (_imageBytesList.length > 1) ...[
                          const SizedBox(height: 12),
                          SizedBox(
                            height: 120,
                            child: ListView.builder(
                              scrollDirection: Axis.horizontal,
                              itemCount: _imageBytesList.length,
                              itemBuilder: (ctx, i) {
                                return Container(
                                  width: 120,
                                  margin: const EdgeInsets.only(right: 10),
                                  child: Stack(
                                    children: [
                                      ClipRRect(
                                        borderRadius: BorderRadius.circular(16),
                                        child: Image.memory(
                                          _imageBytesList[i],
                                          width: 120,
                                          height: 120,
                                          fit: BoxFit.cover,
                                        ),
                                      ),
                                      Positioned(
                                        top: 6,
                                        right: 6,
                                        child: GestureDetector(
                                          onTap: () {
                                            HapticFeedback.lightImpact();
                                            setState(() {
                                              _imageBytesList.removeAt(i);
                                              _imageFiles.removeAt(i);
                                              _imageBytes =
                                                  _imageBytesList.isNotEmpty
                                                      ? _imageBytesList.first
                                                      : null;
                                              _imageFile =
                                                  _imageFiles.isNotEmpty
                                                      ? _imageFiles.first
                                                      : null;
                                            });
                                          },
                                          child: Container(
                                            padding: const EdgeInsets.all(5),
                                            decoration: BoxDecoration(
                                              color: Colors.black
                                                  .withValues(alpha: 0.72),
                                              shape: BoxShape.circle,
                                            ),
                                            child: const Icon(
                                                Icons.close_rounded,
                                                color: Colors.white,
                                                size: 14),
                                          ),
                                        ),
                                      ),
                                      Positioned(
                                        bottom: 6,
                                        left: 6,
                                        child: Container(
                                          padding: const EdgeInsets.symmetric(
                                              horizontal: 6, vertical: 2),
                                          decoration: BoxDecoration(
                                            color: Colors.black
                                                .withValues(alpha: 0.65),
                                            borderRadius:
                                                BorderRadius.circular(8),
                                          ),
                                          child: Text(
                                            '${i + 1}/${_imageBytesList.length}',
                                            style: const TextStyle(
                                                color: Colors.white,
                                                fontSize: 10,
                                                fontWeight: FontWeight.bold),
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                );
                              },
                            ),
                          ),
                        ] else if (_imageBytes != null) ...[
                          const SizedBox(height: 12),
                          Stack(
                            children: [
                              Container(
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(18),
                                  boxShadow: [
                                    BoxShadow(
                                      color:
                                          Colors.black.withValues(alpha: 0.2),
                                      blurRadius: 14,
                                      offset: const Offset(0, 4),
                                    ),
                                  ],
                                ),
                                child: ClipRRect(
                                  borderRadius: BorderRadius.circular(18),
                                  child: Image.memory(
                                    _imageBytes!,
                                    width: double.infinity,
                                    height: 195,
                                    fit: BoxFit.cover,
                                  ),
                                ),
                              ),
                              Positioned(
                                top: 8,
                                right: 8,
                                child: GestureDetector(
                                  onTap: () {
                                    HapticFeedback.lightImpact();
                                    setState(() {
                                      _imageFile = null;
                                      _imageBytes = null;
                                      _imageFiles.clear();
                                      _imageBytesList.clear();
                                    });
                                  },
                                  child: Container(
                                    padding: const EdgeInsets.all(7),
                                    decoration: BoxDecoration(
                                      color:
                                          Colors.black.withValues(alpha: 0.72),
                                      shape: BoxShape.circle,
                                      border: Border.all(
                                          color: Colors.white
                                              .withValues(alpha: 0.3),
                                          width: 1.2),
                                    ),
                                    child: const Icon(Icons.close_rounded,
                                        color: Colors.white, size: 17),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                        if (_videoFile != null) ...[
                          const SizedBox(height: 12),
                          Container(
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                              color: colors.cardElevated,
                              borderRadius: BorderRadius.circular(18),
                              border: Border.all(
                                  color: const Color(0xFFEF4444)
                                      .withValues(alpha: 0.5),
                                  width: 1.5),
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withValues(alpha: 0.15),
                                  blurRadius: 10,
                                  offset: const Offset(0, 3),
                                ),
                              ],
                            ),
                            child: Row(
                              children: [
                                Container(
                                  padding: const EdgeInsets.all(10),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFFEF4444)
                                        .withValues(alpha: 0.15),
                                    shape: BoxShape.circle,
                                  ),
                                  child: const Icon(Icons.videocam_rounded,
                                      color: Color(0xFFEF4444), size: 24),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      const Text(
                                        'Vídeo adjunto',
                                        style: TextStyle(
                                            fontWeight: FontWeight.bold,
                                            fontSize: 13,
                                            color: Color(0xFFEF4444)),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        _videoName ?? 'video.mp4',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                            color: colors.subtext,
                                            fontSize: 12),
                                      ),
                                    ],
                                  ),
                                ),
                                IconButton(
                                  onPressed: () {
                                    HapticFeedback.lightImpact();
                                    setState(() {
                                      _videoFile = null;
                                      _videoName = null;
                                    });
                                  },
                                  icon:
                                      const Icon(Icons.close_rounded, size: 20),
                                  color: colors.subtext,
                                  tooltip: 'Quitar vídeo',
                                ),
                              ],
                            ),
                          ),
                        ],
                        if (_selectedStickerUrl != null) ...[
                          const SizedBox(height: 12),
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 14, vertical: 10),
                            decoration: BoxDecoration(
                              color: colors.cardElevated,
                              borderRadius: BorderRadius.circular(18),
                              border: Border.all(
                                  color: const Color(0xFF10B981)
                                      .withValues(alpha: 0.4),
                                  width: 1.5),
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withValues(alpha: 0.1),
                                  blurRadius: 10,
                                  offset: const Offset(0, 3),
                                ),
                              ],
                            ),
                            child: Row(
                              children: [
                                Container(
                                  width: 52,
                                  height: 52,
                                  padding: const EdgeInsets.all(4),
                                  decoration: BoxDecoration(
                                    color: Colors.black.withValues(alpha: 0.05),
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: Image.network(
                                    UrlHelper.fixMediaUrl(_selectedStickerUrl!),
                                    fit: BoxFit.contain,
                                    errorBuilder: (_, __, ___) => const Icon(
                                        Icons.broken_image_rounded,
                                        size: 28),
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      const Text(
                                        'Sticker adjunto',
                                        style: TextStyle(
                                            fontWeight: FontWeight.bold,
                                            fontSize: 13,
                                            color: Color(0xFF10B981)),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        'Se mostrará de forma limpia en tu publicación',
                                        style: TextStyle(
                                            color: colors.subtext,
                                            fontSize: 11),
                                      ),
                                    ],
                                  ),
                                ),
                                IconButton(
                                  onPressed: () {
                                    HapticFeedback.lightImpact();
                                    setState(() => _selectedStickerUrl = null);
                                  },
                                  icon:
                                      const Icon(Icons.close_rounded, size: 20),
                                  color: colors.subtext,
                                  tooltip: 'Quitar sticker',
                                ),
                              ],
                            ),
                          ),
                        ],
                        if (_showPollCreator) ...[
                          const SizedBox(height: 14),
                          _buildPollEditor(colors, textColor),
                        ],
                        const SizedBox(height: 12),
                        _buildQuickToolsRibbon(colors),
                        const SizedBox(height: 10),
                        SizedBox(
                          height: 32,
                          child: ListView(
                            scrollDirection: Axis.horizontal,
                            children: _popularTags.map((tag) {
                              return GestureDetector(
                                onTap: () => _insertText(tag),
                                child: Container(
                                  margin: const EdgeInsets.only(right: 6),
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 10, vertical: 6),
                                  decoration: BoxDecoration(
                                    color: colors.inputBg,
                                    borderRadius: BorderRadius.circular(16),
                                    border: Border.all(
                                        color: colors.border
                                            .withValues(alpha: 0.6)),
                                  ),
                                  child: Text(
                                    tag,
                                    style: TextStyle(
                                      color: colors.primary,
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                              );
                            }).toList(),
                          ),
                        ),
                        const SizedBox(height: 10),
                        SizedBox(
                          height: 34,
                          child: ListView(
                            scrollDirection: Axis.horizontal,
                            children: _quickEmojis.map((emoji) {
                              return GestureDetector(
                                onTap: () => _insertText(emoji),
                                child: Container(
                                  margin: const EdgeInsets.only(right: 6),
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 10, vertical: 4),
                                  decoration: BoxDecoration(
                                    color: colors.inputBg,
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  child: Center(
                                    child: Text(
                                      emoji,
                                      style: const TextStyle(fontSize: 16),
                                    ),
                                  ),
                                ),
                              );
                            }).toList(),
                          ),
                        ),
                      ] else ...[
                        _buildLivePreview(colors),
                      ],
                      const SizedBox(height: 16),
                      Row(
                        children: [
                          ElevatedButton.icon(
                            onPressed: _showCreativeToolsDropdown,
                            icon: Icon(Icons.auto_awesome_rounded,
                                size: 16, color: colors.primary),
                            label: Text(
                              'Herramientas',
                              style: TextStyle(
                                color: colors.primary,
                                fontWeight: FontWeight.w800,
                                fontSize: 13,
                              ),
                            ),
                            style: ElevatedButton.styleFrom(
                              backgroundColor:
                                  colors.primary.withValues(alpha: 0.12),
                              elevation: 0,
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 13, vertical: 10),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14),
                                side: BorderSide(
                                    color:
                                        colors.primary.withValues(alpha: 0.3)),
                              ),
                            ),
                          ),
                          const Spacer(),
                          CharacterRing(
                            count: _controller.text.length,
                            maxChars: _maxChars,
                            colors: colors,
                          ),
                          const SizedBox(width: 14),
                          AnimatedContainer(
                            duration: const Duration(milliseconds: 200),
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(16),
                              gradient:
                                  canPublish ? colors.primaryGradient : null,
                              color: canPublish
                                  ? null
                                  : colors.border.withValues(alpha: 0.4),
                              boxShadow: canPublish
                                  ? [
                                      BoxShadow(
                                        color: colors.primary
                                            .withValues(alpha: 0.45),
                                        blurRadius: 14,
                                        offset: const Offset(0, 3),
                                      ),
                                    ]
                                  : null,
                            ),
                            child: ElevatedButton(
                              onPressed: canPublish ? _publish : null,
                              style: ElevatedButton.styleFrom(
                                backgroundColor: Colors.transparent,
                                shadowColor: Colors.transparent,
                                disabledBackgroundColor: Colors.transparent,
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 20, vertical: 11),
                                shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(16)),
                              ),
                              child: _isPosting
                                  ? Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        SizedBox(
                                          width: 16,
                                          height: 16,
                                          child: CircularProgressIndicator(
                                              strokeWidth: 2,
                                              color: colors.onPrimary),
                                        ),
                                        const SizedBox(width: 8),
                                        Text(
                                          'Publicando...',
                                          style: TextStyle(
                                              color: colors.onPrimary,
                                              fontWeight: FontWeight.w800,
                                              fontSize: 13),
                                        ),
                                      ],
                                    )
                                  : Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Icon(
                                          Icons.rocket_launch_rounded,
                                          size: 16,
                                          color: canPublish
                                              ? colors.onPrimary
                                              : colors.subtext
                                                  .withValues(alpha: 0.6),
                                        ),
                                        const SizedBox(width: 6),
                                        Text(
                                          'Publicar',
                                          style: TextStyle(
                                            fontWeight: FontWeight.w900,
                                            fontSize: 14,
                                            color: canPublish
                                                ? colors.onPrimary
                                                : colors.subtext
                                                    .withValues(alpha: 0.6),
                                          ),
                                        ),
                                      ],
                                    ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildTabItem({
    required String title,
    required IconData icon,
    required int index,
    required AppColors colors,
  }) {
    final isSelected = _currentTabIndex == index;
    return GestureDetector(
      onTap: () {
        HapticFeedback.selectionClick();
        setState(() => _currentTabIndex = index);
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
        decoration: BoxDecoration(
          color: isSelected ? colors.primary : Colors.transparent,
          borderRadius: BorderRadius.circular(18),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 15,
              color: isSelected ? Colors.white : colors.subtext,
            ),
            const SizedBox(width: 6),
            Text(
              title,
              style: TextStyle(
                fontSize: 12,
                fontWeight: isSelected ? FontWeight.w800 : FontWeight.w600,
                color: isSelected ? Colors.white : colors.subtext,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAuthorHeader(AppColors colors) {
    final avatarUrl = _currentUser?.avatarUrl;
    final hasAvatar = avatarUrl != null && avatarUrl.trim().isNotEmpty;
    final fixedAvatar = hasAvatar ? UrlHelper.fixMediaUrl(avatarUrl) : '';

    return Row(
      children: [
        AnimatedContainer(
          duration: const Duration(milliseconds: 250),
          width: 42,
          height: 42,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: _isAnonymous
                ? const LinearGradient(
                    colors: [Color(0xFF6366F1), Color(0xFF8B5CF6)])
                : colors.primaryGradient,
            boxShadow: [
              BoxShadow(
                color: (_isAnonymous ? const Color(0xFF6366F1) : colors.primary)
                    .withValues(alpha: 0.35),
                blurRadius: 10,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          padding: const EdgeInsets.all(2),
          child: ClipOval(
            child: _isAnonymous
                ? Container(
                    color: const Color(0xFF1E1B4B),
                    child: const Icon(Icons.masks_rounded,
                        color: Colors.white, size: 22),
                  )
                : (hasAvatar
                    ? Image.network(
                        fixedAvatar,
                        fit: BoxFit.cover,
                        errorBuilder: (_, __, ___) => Container(
                          color: colors.cardElevated,
                          child: Icon(Icons.person_rounded,
                              color: colors.primary, size: 20),
                        ),
                      )
                    : Container(
                        color: colors.cardElevated,
                        child: Icon(Icons.person_rounded,
                            color: colors.primary, size: 20),
                      )),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                _isAnonymous
                    ? 'Modo Anónimo'
                    : (_currentUser?.fullName.isNotEmpty == true
                        ? _currentUser!.fullName
                        : 'Tú'),
                style: TextStyle(
                  color: _isAnonymous ? const Color(0xFF818CF8) : colors.text,
                  fontSize: 14,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.2,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: 2),
              Text(
                _isAnonymous
                    ? '🎭 Identidad protegida'
                    : '@${_currentUser?.username ?? 'usuario'}',
                style: TextStyle(
                  color:
                      _isAnonymous ? const Color(0xFFA5B4FC) : colors.subtext,
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
        const SizedBox(width: 8),
        GestureDetector(
          onTap: () {
            HapticFeedback.lightImpact();
            setState(() => _isAnonymous = !_isAnonymous);
            _scheduleDraftSave();
          },
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: _isAnonymous
                  ? const Color(0xFF6366F1).withValues(alpha: 0.2)
                  : colors.inputBg,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: _isAnonymous
                    ? const Color(0xFF818CF8)
                    : colors.border.withValues(alpha: 0.7),
                width: _isAnonymous ? 1.4 : 1,
              ),
              boxShadow: _isAnonymous
                  ? [
                      BoxShadow(
                        color: const Color(0xFF6366F1).withValues(alpha: 0.28),
                        blurRadius: 8,
                        offset: const Offset(0, 2),
                      ),
                    ]
                  : null,
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  _isAnonymous
                      ? Icons.masks_rounded
                      : Icons.visibility_off_outlined,
                  size: 13,
                  color:
                      _isAnonymous ? const Color(0xFFA5B4FC) : colors.subtext,
                ),
                const SizedBox(width: 5),
                Text(
                  _isAnonymous ? 'Anónimo: SÍ' : 'Anónimo: NO',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    color:
                        _isAnonymous ? const Color(0xFFA5B4FC) : colors.subtext,
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(width: 6),
        IconButton(
          icon: Icon(Icons.close_rounded, color: colors.subtext, size: 20),
          onPressed: () => Navigator.pop(context),
          style: IconButton.styleFrom(
            backgroundColor: colors.inputBg,
            minimumSize: const Size(34, 34),
            padding: EdgeInsets.zero,
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          ),
        ),
      ],
    );
  }

  Widget _buildTabsRow(AppColors colors) {
    return Row(
      children: [
        Container(
          padding: const EdgeInsets.all(3),
          decoration: BoxDecoration(
            color: colors.inputBg,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: colors.border.withValues(alpha: 0.6)),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              _buildTabItem(
                  title: 'Editor',
                  icon: Icons.edit_note_rounded,
                  index: 0,
                  colors: colors),
              _buildTabItem(
                  title: 'Previa',
                  icon: Icons.visibility_rounded,
                  index: 1,
                  colors: colors),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildActiveAddonsRow(AppColors colors) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          if (_isAnonymous) ...[
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                color: const Color(0xFF6366F1).withValues(alpha: 0.18),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                    color: const Color(0xFF818CF8).withValues(alpha: 0.5)),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.masks_rounded,
                      size: 14, color: Color(0xFFA5B4FC)),
                  const SizedBox(width: 5),
                  const Text('Modo Anónimo activo',
                      style: TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 12,
                          color: Color(0xFFA5B4FC))),
                  const SizedBox(width: 6),
                  GestureDetector(
                    onTap: () {
                      HapticFeedback.lightImpact();
                      setState(() => _isAnonymous = false);
                    },
                    child: const Icon(Icons.close_rounded,
                        size: 14, color: Color(0xFFA5B4FC)),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
          ],
          if (_videoFile != null) ...[
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                color: const Color(0xFFEF4444).withValues(alpha: 0.18),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                    color: const Color(0xFFEF4444).withValues(alpha: 0.5)),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.videocam_rounded,
                      size: 14, color: Color(0xFFFCA5A5)),
                  const SizedBox(width: 5),
                  Text(_videoName ?? 'Vídeo adjunto',
                      style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 12,
                          color: Color(0xFFFCA5A5))),
                  const SizedBox(width: 6),
                  GestureDetector(
                    onTap: () {
                      HapticFeedback.lightImpact();
                      setState(() {
                        _videoFile = null;
                        _videoName = null;
                      });
                    },
                    child: const Icon(Icons.close_rounded,
                        size: 14, color: Color(0xFFFCA5A5)),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
          ],
          if (_selectedFeeling != null) ...[
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                color: const Color(0xFFF59E0B).withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                    color: const Color(0xFFF59E0B).withValues(alpha: 0.4)),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(_selectedFeeling!,
                      style: const TextStyle(
                          fontWeight: FontWeight.w700, fontSize: 12)),
                  const SizedBox(width: 6),
                  GestureDetector(
                    onTap: () => setState(() => _selectedFeeling = null),
                    child: const Icon(Icons.close_rounded,
                        size: 14, color: Colors.amber),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
          ],
          if (_selectedLocation != null) ...[
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                color: const Color(0xFF38BDF8).withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                    color: const Color(0xFF38BDF8).withValues(alpha: 0.4)),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.location_on_rounded,
                      size: 14, color: Color(0xFF38BDF8)),
                  const SizedBox(width: 4),
                  Text(_selectedLocation!,
                      style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 12,
                          color: Color(0xFF38BDF8))),
                  const SizedBox(width: 6),
                  GestureDetector(
                    onTap: () => setState(() => _selectedLocation = null),
                    child: const Icon(Icons.close_rounded,
                        size: 14, color: Color(0xFF38BDF8)),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
          ],
          if (_selectedMusic != null) ...[
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                color: const Color(0xFFEC4899).withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                    color: const Color(0xFFEC4899).withValues(alpha: 0.4)),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.music_note_rounded,
                      size: 14, color: Color(0xFFEC4899)),
                  const SizedBox(width: 4),
                  Text(_selectedMusic!,
                      style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 12,
                          color: Color(0xFFEC4899))),
                  const SizedBox(width: 6),
                  GestureDetector(
                    onTap: () => setState(() => _selectedMusic = null),
                    child: const Icon(Icons.close_rounded,
                        size: 14, color: Color(0xFFEC4899)),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
          ],
          if (_selectedStickerUrl != null) ...[
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                color: const Color(0xFF10B981).withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                    color: const Color(0xFF10B981).withValues(alpha: 0.4)),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.sticky_note_2_rounded,
                      size: 14, color: Color(0xFF10B981)),
                  const SizedBox(width: 4),
                  const Text('Sticker',
                      style: TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 12,
                          color: Color(0xFF10B981))),
                  const SizedBox(width: 6),
                  GestureDetector(
                    onTap: () => setState(() => _selectedStickerUrl = null),
                    child: const Icon(Icons.close_rounded,
                        size: 14, color: Color(0xFF10B981)),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildQuickToolsRibbon(AppColors colors) {
    return SizedBox(
      height: 38,
      child: ListView(
        scrollDirection: Axis.horizontal,
        children: [
          _buildToolPill(
            icon: Icons.sticky_note_2_rounded,
            label: 'Sticker',
            color: const Color(0xFF10B981),
            isActive: _selectedStickerUrl != null,
            onTap: _showStickerPicker,
          ),
          const SizedBox(width: 6),
          _buildToolPill(
            icon: Icons.poll_rounded,
            label: 'Encuesta',
            color: const Color(0xFF8B5CF6),
            isActive: _showPollCreator,
            onTap: () {
              HapticFeedback.lightImpact();
              setState(() => _showPollCreator = !_showPollCreator);
              _scheduleDraftSave();
            },
          ),
          const SizedBox(width: 6),
          _buildToolPill(
            icon: Icons.masks_rounded,
            label: _isAnonymous ? 'Anónimo ON' : 'Anónimo',
            color: const Color(0xFF6366F1),
            isActive: _isAnonymous,
            onTap: () {
              HapticFeedback.lightImpact();
              setState(() => _isAnonymous = !_isAnonymous);
              _scheduleDraftSave();
            },
          ),
          const SizedBox(width: 6),
          _buildToolPill(
            icon: Icons.photo_library_rounded,
            label: 'Foto',
            color: const Color(0xFF10B981),
            isActive: _imageBytes != null,
            onTap: () => _pickImage(ImageSource.gallery),
          ),
          const SizedBox(width: 6),
          _buildToolPill(
            icon: Icons.camera_alt_rounded,
            label: 'Cámara',
            color: const Color(0xFF06B6D4),
            isActive: false,
            onTap: () => _pickImage(ImageSource.camera),
          ),
          const SizedBox(width: 6),
          _buildToolPill(
            icon: Icons.videocam_rounded,
            label: 'Vídeo',
            color: const Color(0xFFEF4444),
            isActive: _videoFile != null,
            onTap: () => _pickVideo(ImageSource.gallery),
          ),
          const SizedBox(width: 6),
          _buildToolPill(
            icon: Icons.palette_rounded,
            label: 'Temas',
            color: const Color(0xFFA855F7),
            isActive: _selectedCardTheme != null ||
                _customCardImageBytes != null ||
                _showThemeStrip,
            onTap: () {
              HapticFeedback.lightImpact();
              setState(() => _showThemeStrip = !_showThemeStrip);
            },
          ),
          const SizedBox(width: 6),
          _buildToolPill(
            icon: Icons.poll_rounded,
            label: 'Encuesta',
            color: const Color(0xFFF59E0B),
            isActive: _showPollCreator,
            onTap: () {
              HapticFeedback.lightImpact();
              setState(() => _showPollCreator = !_showPollCreator);
              _scheduleDraftSave();
            },
          ),
          const SizedBox(width: 6),
          _buildToolPill(
            icon: Icons.sentiment_satisfied_alt_rounded,
            label: 'Estado',
            color: const Color(0xFFEC4899),
            isActive: _selectedFeeling != null,
            onTap: _showFeelingsPicker,
          ),
          const SizedBox(width: 6),
          _buildToolPill(
            icon: Icons.location_on_rounded,
            label: 'Ubicación',
            color: const Color(0xFF38BDF8),
            isActive: _selectedLocation != null,
            onTap: _showLocationDialog,
          ),
          const SizedBox(width: 6),
          _buildToolPill(
            icon: Icons.music_note_rounded,
            label: 'Música',
            color: const Color(0xFF8B5CF6),
            isActive: _selectedMusic != null,
            onTap: _showMusicDialog,
          ),
        ],
      ),
    );
  }

  Widget _buildToolPill({
    required IconData icon,
    required String label,
    required Color color,
    required bool isActive,
    required VoidCallback onTap,
  }) {
    final colors = AppColors.of(context);
    return GestureDetector(
      onTap: () {
        HapticFeedback.lightImpact();
        onTap();
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
        decoration: BoxDecoration(
          color: isActive ? color.withValues(alpha: 0.18) : colors.inputBg,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: isActive ? color : colors.border.withValues(alpha: 0.6),
            width: isActive ? 1.4 : 1,
          ),
          boxShadow: isActive
              ? [
                  BoxShadow(
                    color: color.withValues(alpha: 0.25),
                    blurRadius: 8,
                    offset: const Offset(0, 2),
                  ),
                ]
              : null,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 16, color: isActive ? color : colors.subtext),
            const SizedBox(width: 5),
            Text(
              label,
              style: TextStyle(
                fontSize: 12,
                fontWeight: isActive ? FontWeight.w800 : FontWeight.w600,
                color: isActive ? color : colors.subtext,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildThemeSelectorStrip(AppColors colors) {
    return AnimatedCrossFade(
      duration: const Duration(milliseconds: 220),
      crossFadeState: _showThemeStrip
          ? CrossFadeState.showSecond
          : CrossFadeState.showFirst,
      firstChild: const SizedBox.shrink(),
      secondChild: Container(
        margin: const EdgeInsets.symmetric(vertical: 8),
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: colors.inputBg,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: colors.border.withValues(alpha: 0.6)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.palette_rounded, size: 14, color: colors.primary),
                const SizedBox(width: 6),
                Text(
                  'Elige un fondo festivo o gradiente:',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: colors.text,
                  ),
                ),
                const Spacer(),
                GestureDetector(
                  onTap: _showFestiveCardPicker,
                  child: Text(
                    'Ver todos ↗',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: colors.primary,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            SizedBox(
              height: 64,
              child: ListView(
                scrollDirection: Axis.horizontal,
                children: [
                  GestureDetector(
                    onTap: () {
                      HapticFeedback.lightImpact();
                      setState(() {
                        _selectedCardTheme = null;
                        _customCardImageBytes = null;
                      });
                    },
                    child: Container(
                      width: 58,
                      margin: const EdgeInsets.only(right: 8),
                      decoration: BoxDecoration(
                        color: colors.cardElevated,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: (_selectedCardTheme == null &&
                                  _customCardImageBytes == null)
                              ? colors.primary
                              : colors.border,
                          width: (_selectedCardTheme == null &&
                                  _customCardImageBytes == null)
                              ? 2
                              : 1,
                        ),
                      ),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.block_rounded,
                              size: 18, color: colors.subtext),
                          const SizedBox(height: 2),
                          Text('Sin tema',
                              style: TextStyle(
                                  fontSize: 9,
                                  color: colors.subtext,
                                  fontWeight: FontWeight.w600)),
                        ],
                      ),
                    ),
                  ),
                  GestureDetector(
                    onTap: () => _pickCustomCardImage(ImageSource.gallery),
                    child: Container(
                      width: 64,
                      margin: const EdgeInsets.only(right: 8),
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          colors: [Color(0xFF3B82F6), Color(0xFF8B5CF6)],
                        ),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: _customCardImageBytes != null
                              ? Colors.white
                              : Colors.transparent,
                          width: _customCardImageBytes != null ? 2.5 : 1,
                        ),
                      ),
                      child: const Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.crop_original_rounded,
                              size: 18, color: Colors.white),
                          SizedBox(height: 2),
                          Text('Mi Foto',
                              style: TextStyle(
                                  fontSize: 9,
                                  color: Colors.white,
                                  fontWeight: FontWeight.w700)),
                        ],
                      ),
                    ),
                  ),
                  ...PostCardTheme.allThemes.map((theme) {
                    final isSelected = _selectedCardTheme?.id == theme.id;
                    return GestureDetector(
                      onTap: () {
                        HapticFeedback.selectionClick();
                        setState(() {
                          _selectedCardTheme = theme;
                          _customCardImageBytes = null;
                          _imageFile = null;
                          _imageBytes = null;
                        });
                      },
                      child: Container(
                        width: 72,
                        margin: const EdgeInsets.only(right: 8),
                        decoration: BoxDecoration(
                          gradient: theme.gradient,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: isSelected
                                ? Colors.white
                                : theme.accentColor.withValues(alpha: 0.6),
                            width: isSelected ? 2.5 : 1,
                          ),
                          boxShadow: isSelected
                              ? [
                                  BoxShadow(
                                    color: theme.accentColor
                                        .withValues(alpha: 0.6),
                                    blurRadius: 8,
                                    spreadRadius: 1,
                                  ),
                                ]
                              : null,
                        ),
                        padding: const EdgeInsets.symmetric(
                            horizontal: 4, vertical: 6),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(theme.badgeEmoji,
                                style: const TextStyle(fontSize: 16)),
                            const SizedBox(height: 2),
                            Text(
                              theme.name,
                              style: TextStyle(
                                fontSize: 9,
                                color: theme.textColor,
                                fontWeight: FontWeight.w800,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              textAlign: TextAlign.center,
                            ),
                          ],
                        ),
                      ),
                    );
                  }),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildEditorInput(AppColors colors, Color textColor) {
    if (_customCardImageBytes != null && _imageFile == null) {
      return Container(
        constraints: const BoxConstraints(minHeight: 185),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(22),
          image: DecorationImage(
            image: MemoryImage(_customCardImageBytes!),
            fit: BoxFit.cover,
          ),
          border: Border.all(
            color: Colors.white.withValues(alpha: 0.6),
            width: 1.8,
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.4),
              blurRadius: 18,
              offset: const Offset(0, 5),
            ),
          ],
        ),
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            Row(
              children: [
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.45),
                    borderRadius: BorderRadius.circular(14),
                    border:
                        Border.all(color: Colors.white.withValues(alpha: 0.4)),
                  ),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.photo_rounded, size: 12, color: Colors.white),
                      SizedBox(width: 5),
                      Text(
                        'Foto Personalizada',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ],
                  ),
                ),
                const Spacer(),
                GestureDetector(
                  onTap: () {
                    HapticFeedback.lightImpact();
                    setState(() => _customCardImageBytes = null);
                  },
                  child: Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.5),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Row(
                      children: [
                        Icon(Icons.close_rounded,
                            size: 12, color: Colors.white70),
                        SizedBox(width: 4),
                        Text('Quitar',
                            style: TextStyle(
                                color: Colors.white70,
                                fontSize: 10,
                                fontWeight: FontWeight.bold)),
                      ],
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            TextField(
              controller: _controller,
              minLines: 3,
              maxLines: 8,
              keyboardType: TextInputType.multiline,
              autofocus: true,
              textAlign: TextAlign.center,
              onChanged: (_) => setState(() {}),
              style: const TextStyle(
                fontSize: 18,
                color: Colors.white,
                fontWeight: FontWeight.bold,
                shadows: [
                  Shadow(
                    color: Colors.black,
                    offset: Offset(0, 1),
                    blurRadius: 4,
                  ),
                ],
              ),
              decoration: InputDecoration(
                hintText: '¿Qué quieres decir sobre esta foto?...',
                hintStyle: TextStyle(
                    color: Colors.white.withValues(alpha: 0.8), fontSize: 16),
                border: InputBorder.none,
              ),
            ),
          ],
        ),
      );
    }

    if (_selectedCardTheme != null && _imageFile == null) {
      final theme = _selectedCardTheme!;
      return Container(
        constraints: const BoxConstraints(minHeight: 180),
        decoration: BoxDecoration(
          gradient: theme.gradient,
          borderRadius: BorderRadius.circular(22),
          border: Border.all(
            color: theme.accentColor.withValues(alpha: 0.6),
            width: 1.5,
          ),
          boxShadow: [
            BoxShadow(
              color: theme.colors.first.withValues(alpha: 0.35),
              blurRadius: 18,
              offset: const Offset(0, 5),
            ),
          ],
        ),
        padding: const EdgeInsets.all(16),
        child: Stack(
          children: [
            if (theme.iconCorner != null)
              Positioned(
                top: -8,
                right: -8,
                child: Opacity(
                  opacity: 0.15,
                  child: Icon(theme.iconCorner, size: 90, color: Colors.white),
                ),
              ),
            Column(
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.28),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                            color: theme.accentColor.withValues(alpha: 0.5)),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(theme.badgeEmoji,
                              style: const TextStyle(fontSize: 12)),
                          const SizedBox(width: 5),
                          Text(
                            theme.badgeLabel,
                            style: TextStyle(
                              color: theme.accentColor,
                              fontSize: 11,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const Spacer(),
                    GestureDetector(
                      onTap: () {
                        HapticFeedback.lightImpact();
                        setState(() => _selectedCardTheme = null);
                      },
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 4),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.35),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: const Row(
                          children: [
                            Icon(Icons.close_rounded,
                                size: 12, color: Colors.white70),
                            SizedBox(width: 4),
                            Text('Quitar',
                                style: TextStyle(
                                    color: Colors.white70,
                                    fontSize: 10,
                                    fontWeight: FontWeight.bold)),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _controller,
                  minLines: 3,
                  maxLines: 8,
                  keyboardType: TextInputType.multiline,
                  autofocus: true,
                  textAlign: TextAlign.center,
                  onChanged: (_) => setState(() {}),
                  style: TextStyle(
                    fontSize: 18,
                    color: theme.textColor,
                    fontWeight: FontWeight.bold,
                    shadows: [
                      Shadow(
                        color: Colors.black.withValues(alpha: 0.4),
                        offset: const Offset(0, 1),
                        blurRadius: 3,
                      ),
                    ],
                  ),
                  decoration: InputDecoration(
                    hintText: '¿Qué quieres decir al mundo?...',
                    hintStyle: TextStyle(
                        color: theme.textColor.withValues(alpha: 0.7),
                        fontSize: 17),
                    border: InputBorder.none,
                  ),
                ),
              ],
            ),
          ],
        ),
      );
    }

    final textLength = _controller.text.length;
    final isShortThought = textLength < 75 &&
        _imageFile == null &&
        _customCardImageBytes == null &&
        _selectedCardTheme == null;
    final dynamicFontSize = isShortThought ? 19.0 : 16.0;
    final dynamicFontWeight =
        isShortThought ? FontWeight.w600 : FontWeight.w400;

    final textFieldWidget = TextField(
      controller: _controller,
      minLines: 3,
      maxLines: 12,
      keyboardType: TextInputType.multiline,
      autofocus: true,
      onChanged: (_) => _onInputChanged(),
      style: TextStyle(
        fontSize: dynamicFontSize,
        fontWeight: dynamicFontWeight,
        color: textColor,
        height: 1.45,
      ),
      decoration: InputDecoration(
        hintText: _isAnonymous
            ? '¿Qué quieres compartir de forma anónima?...'
            : '¿Qué estás pensando hoy?...',
        hintStyle: TextStyle(
          color: colors.subtext.withValues(alpha: 0.65),
          fontSize: isShortThought ? 18 : 15,
        ),
        filled: true,
        fillColor: colors.inputBg,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(18),
          borderSide: BorderSide(color: colors.border.withValues(alpha: 0.6)),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(18),
          borderSide: BorderSide(color: colors.border.withValues(alpha: 0.6)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(18),
          borderSide: BorderSide(color: colors.primary, width: 1.8),
        ),
        contentPadding: const EdgeInsets.all(16),
      ),
    );

    if (_mentionSuggestions.isEmpty && _hashtagSuggestions.isEmpty) {
      return textFieldWidget;
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        _buildMentionSuggestions(colors),
        textFieldWidget,
      ],
    );
  }

  Widget _buildMentionSuggestions(AppColors colors) {
    if (_mentionSuggestions.isEmpty && _hashtagSuggestions.isEmpty) {
      return const SizedBox.shrink();
    }
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: colors.card,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: colors.primary.withValues(alpha: 0.35)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.15),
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
                      ? Text(user.username[0].toUpperCase())
                      : null,
                ),
                label: Text('@${user.username}'),
                backgroundColor: colors.inputBg,
                labelStyle: TextStyle(
                  color: colors.primary,
                  fontWeight: FontWeight.w600,
                  fontSize: 13,
                ),
                onPressed: () => _selectMention(user),
              ),
            );
          }).toList()
            ..addAll(_hashtagSuggestions.map((tag) => Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: ActionChip(
                    avatar: Icon(Icons.tag_rounded,
                        size: 17, color: colors.primary),
                    label: Text(tag.startsWith('#') ? tag : '#$tag'),
                    backgroundColor: colors.inputBg,
                    labelStyle: TextStyle(
                      color: colors.primary,
                      fontWeight: FontWeight.w600,
                      fontSize: 13,
                    ),
                    onPressed: () => _selectHashtag(tag),
                  ),
                ))),
        ),
      ),
    );
  }

  Widget _buildPollEditor(AppColors colors, Color textColor) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: colors.inputBg,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: colors.primary.withValues(alpha: 0.35)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.poll_rounded, color: colors.primary, size: 18),
              const SizedBox(width: 8),
              Text(
                'Crear Encuesta Interactiva',
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                  color: colors.primary,
                  fontSize: 14,
                ),
              ),
              const Spacer(),
              GestureDetector(
                onTap: () {
                  HapticFeedback.lightImpact();
                  setState(() => _showPollCreator = false);
                },
                child:
                    Icon(Icons.close_rounded, color: colors.subtext, size: 18),
              ),
            ],
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _pollQuestionController,
            style: TextStyle(color: textColor, fontSize: 14),
            decoration: InputDecoration(
              hintText: 'Pregunta de la encuesta (opcional)',
              hintStyle: TextStyle(
                  color: colors.subtext.withValues(alpha: 0.7), fontSize: 13),
              isDense: true,
              filled: true,
              fillColor: colors.cardElevated,
              contentPadding:
                  const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide(color: colors.border),
              ),
            ),
          ),
          const SizedBox(height: 10),
          ...List.generate(_pollOptionControllers.length, (i) {
            return Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _pollOptionControllers[i],
                      style: TextStyle(color: textColor, fontSize: 13),
                      decoration: InputDecoration(
                        hintText: 'Opción ${i + 1}',
                        hintStyle: TextStyle(
                            color: colors.subtext.withValues(alpha: 0.7),
                            fontSize: 12),
                        isDense: true,
                        filled: true,
                        fillColor: colors.cardElevated,
                        contentPadding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 10),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: BorderSide(color: colors.border),
                        ),
                      ),
                    ),
                  ),
                  if (_pollOptionControllers.length > 2) ...[
                    const SizedBox(width: 6),
                    GestureDetector(
                      onTap: () => _removePollOption(i),
                      child: Icon(Icons.remove_circle_outline_rounded,
                          color: Colors.red.shade400, size: 20),
                    ),
                  ],
                ],
              ),
            );
          }),
          Row(
            children: [
              if (_pollOptionControllers.length < 4)
                TextButton.icon(
                  onPressed: _addPollOption,
                  icon:
                      Icon(Icons.add_rounded, size: 18, color: colors.primary),
                  label: Text(
                    'Añadir opción (${_pollOptionControllers.length}/4)',
                    style: TextStyle(
                        color: colors.primary,
                        fontSize: 12,
                        fontWeight: FontWeight.w700),
                  ),
                ),
              const Spacer(),
              DropdownButton<String>(
                value: _pollDuration,
                dropdownColor: colors.cardElevated,
                underline: const SizedBox(),
                style: TextStyle(
                    color: colors.subtext,
                    fontSize: 12,
                    fontWeight: FontWeight.w600),
                items: _pollDurations.map((d) {
                  return DropdownMenuItem(value: d, child: Text('⏱ $d'));
                }).toList(),
                onChanged: (v) {
                  if (v != null) {
                    setState(() => _pollDuration = v);
                    _scheduleDraftSave();
                  }
                },
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildLivePreview(AppColors colors) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: colors.inputBg,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: colors.primary.withValues(alpha: 0.3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              CircleAvatar(
                radius: 18,
                backgroundColor: colors.primary.withValues(alpha: 0.2),
                child: Icon(
                  _isAnonymous
                      ? Icons.visibility_off_rounded
                      : Icons.person_rounded,
                  size: 18,
                  color: colors.primary,
                ),
              ),
              const SizedBox(width: 10),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    _isAnonymous ? 'Anónimo' : 'Tú (Vista previa)',
                    style: TextStyle(
                        color: colors.text,
                        fontWeight: FontWeight.bold,
                        fontSize: 14),
                  ),
                  Text(
                    'Ahora mismo',
                    style: TextStyle(color: colors.subtext, fontSize: 11),
                  ),
                ],
              ),
              const Spacer(),
              if (_selectedFeeling != null)
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF59E0B).withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    _selectedFeeling!,
                    style: const TextStyle(
                        fontSize: 11, fontWeight: FontWeight.w700),
                  ),
                ),
            ],
          ),
          if (_selectedLocation != null || _selectedMusic != null) ...[
            const SizedBox(height: 8),
            Row(
              children: [
                if (_selectedLocation != null) ...[
                  const Icon(Icons.location_on_rounded,
                      size: 13, color: Color(0xFF38BDF8)),
                  const SizedBox(width: 3),
                  Text(
                    _selectedLocation!,
                    style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFF38BDF8)),
                  ),
                  const SizedBox(width: 8),
                ],
                if (_selectedMusic != null) ...[
                  const Icon(Icons.music_note_rounded,
                      size: 13, color: Color(0xFFEC4899)),
                  const SizedBox(width: 3),
                  Text(
                    _selectedMusic!,
                    style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFFEC4899)),
                  ),
                ],
              ],
            ),
          ],
          const SizedBox(height: 14),
          if (_customCardImageBytes != null && _imageFile == null) ...[
            Container(
              constraints: const BoxConstraints(minHeight: 140),
              width: double.infinity,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(18),
                image: DecorationImage(
                  image: MemoryImage(_customCardImageBytes!),
                  fit: BoxFit.cover,
                ),
                border: Border.all(
                    color: Colors.white.withValues(alpha: 0.6), width: 1.5),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.35),
                    blurRadius: 14,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: Container(
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.35),
                  borderRadius: BorderRadius.circular(17),
                ),
                padding: const EdgeInsets.all(16),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 3),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.4),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                            color: Colors.white.withValues(alpha: 0.35)),
                      ),
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.photo_rounded,
                              size: 12, color: Colors.white),
                          SizedBox(width: 4),
                          Text(
                            'Foto Personalizada',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 11,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 10),
                    Center(
                      child: Text(
                        _controller.text.isNotEmpty
                            ? _controller.text
                            : 'Tu texto destacado aquí...',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          shadows: [
                            Shadow(
                              color: Colors.black,
                              offset: Offset(0, 1),
                              blurRadius: 4,
                            ),
                          ],
                        ),
                        textAlign: TextAlign.center,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ] else if (_selectedCardTheme != null && _imageFile == null) ...[
            Container(
              constraints: const BoxConstraints(minHeight: 130),
              width: double.infinity,
              decoration: BoxDecoration(
                gradient: _selectedCardTheme!.gradient,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(
                    color:
                        _selectedCardTheme!.accentColor.withValues(alpha: 0.6),
                    width: 1.5),
                boxShadow: [
                  BoxShadow(
                    color: _selectedCardTheme!.colors.first
                        .withValues(alpha: 0.35),
                    blurRadius: 14,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: Stack(
                children: [
                  if (_selectedCardTheme!.iconCorner != null)
                    Positioned(
                      top: -6,
                      right: -6,
                      child: Opacity(
                        opacity: 0.15,
                        child: Icon(_selectedCardTheme!.iconCorner,
                            size: 75, color: Colors.white),
                      ),
                    ),
                  Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 10, vertical: 3),
                          decoration: BoxDecoration(
                            color: Colors.black.withValues(alpha: 0.25),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                                color: _selectedCardTheme!.accentColor
                                    .withValues(alpha: 0.5)),
                          ),
                          child: Text(
                            '${_selectedCardTheme!.badgeEmoji} ${_selectedCardTheme!.badgeLabel}',
                            style: TextStyle(
                              color: _selectedCardTheme!.accentColor,
                              fontSize: 11,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                        const SizedBox(height: 10),
                        Center(
                          child: Text(
                            _controller.text.isNotEmpty
                                ? _controller.text
                                : 'Tu texto destacado aquí...',
                            style: TextStyle(
                              color: _selectedCardTheme!.textColor,
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                            ),
                            textAlign: TextAlign.center,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ] else ...[
            Text(
              _controller.text.isNotEmpty
                  ? _controller.text
                  : '(Sin texto escrito aún)',
              style: TextStyle(
                color:
                    _controller.text.isNotEmpty ? colors.text : colors.subtext,
                fontSize: 14,
                height: 1.4,
              ),
            ),
          ],
          if (_selectedStickerUrl != null) ...[
            const SizedBox(height: 12),
            Center(
              child: Container(
                constraints: const BoxConstraints(
                  maxWidth: 160,
                  maxHeight: 160,
                ),
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(16),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.08),
                      blurRadius: 10,
                      offset: const Offset(0, 3),
                    ),
                  ],
                ),
                child: Image.network(
                  UrlHelper.fixMediaUrl(_selectedStickerUrl!),
                  fit: BoxFit.contain,
                  errorBuilder: (_, __, ___) => const SizedBox.shrink(),
                ),
              ),
            ),
          ],
          if (_imageBytes != null) ...[
            const SizedBox(height: 12),
            ClipRRect(
              borderRadius: BorderRadius.circular(14),
              child: Image.memory(_imageBytes!,
                  height: 160, width: double.infinity, fit: BoxFit.cover),
            ),
          ],
          if (_videoFile != null) ...[
            const SizedBox(height: 12),
            Container(
              height: 160,
              width: double.infinity,
              decoration: BoxDecoration(
                color: const Color(0xFF0F172A),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                    color: const Color(0xFFEF4444).withValues(alpha: 0.5)),
              ),
              child: Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: const BoxDecoration(
                        color: Color(0xFFEF4444),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(Icons.play_arrow_rounded,
                          color: Colors.white, size: 28),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      _videoName ?? 'Vídeo adjunto',
                      style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w600,
                          fontSize: 13),
                    ),
                  ],
                ),
              ),
            ),
          ],
          if (_showPollCreator) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: colors.cardElevated,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: colors.border),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    _pollQuestionController.text.isNotEmpty
                        ? _pollQuestionController.text
                        : '📊 Encuesta',
                    style: TextStyle(
                        fontWeight: FontWeight.bold,
                        color: colors.text,
                        fontSize: 13),
                  ),
                  const SizedBox(height: 8),
                  ..._pollOptionControllers.map((opt) {
                    return Container(
                      margin: const EdgeInsets.only(bottom: 6),
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 8),
                      decoration: BoxDecoration(
                        color: colors.inputBg,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Row(
                        children: [
                          Text(
                            opt.text.isNotEmpty ? opt.text : 'Opción',
                            style: TextStyle(color: colors.text, fontSize: 12),
                          ),
                          const Spacer(),
                          Text('0%',
                              style: TextStyle(
                                  color: colors.subtext, fontSize: 11)),
                        ],
                      ),
                    );
                  }),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}
