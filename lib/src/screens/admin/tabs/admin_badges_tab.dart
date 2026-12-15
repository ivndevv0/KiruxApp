import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:kirux/src/widgets/common/adaptive_icon.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';

import '../../../models/badges/badge_model.dart';
import '../../../services/api/api_service.dart';
import '../../../services/auth/auth_service.dart';
import '../../../theme/app_theme.dart';

const _surface = Color(0xFF131B2A);
const _border = Color(0xFF26354A);
const _text = Color(0xFFF1F5F9);
const _sub = Color(0xFF94A3B8);

const _requirementLabels = <String, String>{
  'manual': 'Manual: la concede el equipo Kirux',
  'anyone': 'Cualquiera puede conseguirla',
  'streak_days': 'Mantener una racha de días',
  'post_count': 'Crear publicaciones',
  'app_hours': 'Pasar horas dentro de la app',
  'post_likes': 'Recibir likes en publicaciones',
  'comment_likes': 'Recibir likes en comentarios',
  'comment_count': 'Escribir comentarios',
  'account_months': 'Antigüedad de la cuenta (meses)',
};

class AdminBadgesTab extends StatefulWidget {
  const AdminBadgesTab({super.key});

  @override
  State<AdminBadgesTab> createState() => _AdminBadgesTabState();
}

class _AdminBadgesTabState extends State<AdminBadgesTab>
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  final TextEditingController _userCtrl = TextEditingController();
  List<BadgeModel> _badges = const [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _userCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    if (mounted) setState(() => _loading = true);
    final badges = await ApiService.getAllBadges();
    if (mounted) {
      setState(() {
        _badges = badges;
        _loading = false;
      });
    }
  }

  void _message(String message, {bool error = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(message),
      behavior: SnackBarBehavior.floating,
      backgroundColor: error ? Colors.red.shade700 : AppTheme.primaryColor,
    ));
  }

  Future<void> _assign(BadgeModel badge, {required bool grant}) async {
    final userId = _userCtrl.text.trim();
    if (userId.isEmpty) {
      _message('Escribe el ID del usuario primero.', error: true);
      return;
    }
    try {
      if (grant) {
        await ApiService.grantBadge(userId, badge.id);
      } else {
        await ApiService.revokeBadge(userId, badge.id);
      }
      _message(grant
          ? 'Insignia concedida al usuario.'
          : 'Insignia retirada del usuario.');
    } catch (error) {
      _message('No se pudo gestionar la insignia: $error', error: true);
    }
  }

  Future<void> _delete(BadgeModel badge) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Borrar insignia'),
        content: Text(
            '¿Quieres borrar «${badge.name}»? También se quitará de los usuarios que la tengan.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Cancelar')),
          FilledButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              child: const Text('Borrar')),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await ApiService.deleteBadge(badge.id);
      if (mounted) {
        setState(() => _badges.removeWhere((item) => item.id == badge.id));
      }
      _message('Insignia borrada.');
    } catch (error) {
      _message('No se pudo borrar la insignia: $error', error: true);
    }
  }

  Future<void> _showCreateBadgeDialog() async {
    final nameCtrl = TextEditingController();
    final descriptionCtrl = TextEditingController();
    final iconCtrl = TextEditingController();
    final targetCtrl = TextEditingController();
    var requirementType = 'manual';
    var rarity = 'common';
    var submitting = false;
    var uploadingImage = false;

    await showDialog<void>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialogState) => AlertDialog(
          backgroundColor: _surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
            side: const BorderSide(color: _border),
          ),
          title: const Text('Crear insignia',
              style: TextStyle(color: _text, fontWeight: FontWeight.w800)),
          content: SizedBox(
            width: 520,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _fieldLabel('Título'),
                  TextField(
                    controller: nameCtrl,
                    maxLength: 80,
                    decoration: _inputDecoration('Ej. Explorador de Kirux'),
                  ),
                  _fieldLabel('Descripción'),
                  TextField(
                    controller: descriptionCtrl,
                    maxLength: 500,
                    minLines: 2,
                    maxLines: 4,
                    decoration:
                        _inputDecoration('Qué representa esta insignia'),
                  ),
                  _fieldLabel('Imagen o emoji'),
                  TextField(
                    controller: iconCtrl,
                    decoration: _inputDecoration('Emoji o URL de imagen'),
                  ),
                  const SizedBox(height: 8),
                  OutlinedButton.icon(
                    onPressed: uploadingImage
                        ? null
                        : () async {
                            final file = await ImagePicker().pickImage(
                              source: ImageSource.gallery,
                              imageQuality: 90,
                              maxWidth: 640,
                              maxHeight: 640,
                            );
                            if (file == null) return;
                            setDialogState(() => uploadingImage = true);
                            try {
                              final url = await ApiService.uploadSticker(file,
                                  throwOnError: true);
                              if (url != null && url.isNotEmpty) {
                                iconCtrl.text = url;
                              }
                            } catch (error) {
                              if (mounted && dialogContext.mounted) {
                                ScaffoldMessenger.of(dialogContext).showSnackBar(
                                  SnackBar(
                                    content: Text(
                                        'No se pudo subir la imagen: $error'),
                                    backgroundColor: Colors.red,
                                  ),
                                );
                              }
                            } finally {
                              if (dialogContext.mounted) {
                                setDialogState(() => uploadingImage = false);
                              }
                            }
                          },
                    icon: uploadingImage
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const AdaptiveIcon(Icons.upload_rounded, size: 18),
                    label: Text(uploadingImage
                        ? 'Subiendo imagen…'
                        : 'Subir imagen personalizada'),
                  ),
                  const SizedBox(height: 10),
                  _fieldLabel('Meta para desbloquear'),
                  DropdownButtonFormField<String>(
                    initialValue: requirementType,
                    dropdownColor: _surface,
                    decoration: _inputDecoration(null),
                    style: const TextStyle(color: _text, fontSize: 14),
                    items: _requirementLabels.entries
                        .map((entry) => DropdownMenuItem<String>(
                              value: entry.key,
                              child: Text(entry.value),
                            ))
                        .toList(),
                    onChanged: (value) {
                      if (value != null) {
                        setDialogState(() => requirementType = value);
                      }
                    },
                  ),
                  if (requirementType != 'manual' &&
                      requirementType != 'anyone') ...[
                    const SizedBox(height: 10),
                    TextField(
                      controller: targetCtrl,
                      keyboardType: TextInputType.number,
                      decoration: _inputDecoration(
                        requirementType == 'account_months'
                            ? 'Meses necesarios'
                            : 'Cantidad necesaria',
                      ),
                    ),
                  ],
                  const SizedBox(height: 10),
                  _fieldLabel('Rareza'),
                  DropdownButtonFormField<String>(
                    initialValue: rarity,
                    dropdownColor: _surface,
                    decoration: _inputDecoration(null),
                    style: const TextStyle(color: _text, fontSize: 14),
                    items: const [
                      DropdownMenuItem(value: 'common', child: Text('Común')),
                      DropdownMenuItem(
                          value: 'uncommon', child: Text('Poco común')),
                      DropdownMenuItem(value: 'rare', child: Text('Rara')),
                      DropdownMenuItem(value: 'epic', child: Text('Épica')),
                      DropdownMenuItem(
                          value: 'legendary', child: Text('Legendaria')),
                    ],
                    onChanged: (value) {
                      if (value != null) setDialogState(() => rarity = value);
                    },
                  ),
                  const SizedBox(height: 8),
                  const Text('Las metas no caducan.',
                      style: TextStyle(color: _sub, fontSize: 12)),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: submitting || uploadingImage
                  ? null
                  : () => Navigator.pop(dialogContext),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              onPressed: submitting || uploadingImage
                  ? null
                  : () async {
                      final name = nameCtrl.text.trim();
                      final targetText = targetCtrl.text.trim();
                      final target =
                          targetText.isEmpty ? null : int.tryParse(targetText);
                      if (name.isEmpty) {
                        _message('El título es obligatorio.', error: true);
                        return;
                      }
                      if (requirementType != 'manual' &&
                          requirementType != 'anyone' &&
                          (target == null || target < 1)) {
                        _message('Indica una meta entera mayor que cero.',
                            error: true);
                        return;
                      }
                      setDialogState(() => submitting = true);
                      final created = await ApiService.createBadge(
                        name: name,
                        description: descriptionCtrl.text.trim(),
                        iconUrl: iconCtrl.text.trim(),
                        rarity: rarity,
                        requirementType: requirementType,
                        requirementTarget: target,
                      );
                      if (created != null) {
                        if (dialogContext.mounted) Navigator.pop(dialogContext);
                        await _load();
                        _message('Insignia creada.');
                      } else {
                        setDialogState(() => submitting = false);
                        _message('No se pudo crear la insignia.', error: true);
                      }
                    },
              style: FilledButton.styleFrom(
                backgroundColor: AppTheme.primaryColor,
                foregroundColor: const Color(0xFF07140B),
              ),
              child: submitting
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Text('Crear'),
            ),
          ],
        ),
      ),
    );
    nameCtrl.dispose();
    descriptionCtrl.dispose();
    iconCtrl.dispose();
    targetCtrl.dispose();
  }

  Widget _fieldLabel(String label) => Padding(
        padding: const EdgeInsets.only(top: 10, bottom: 5),
        child: Text(label,
            style: const TextStyle(
                color: _sub, fontSize: 12, fontWeight: FontWeight.w700)),
      );

  InputDecoration _inputDecoration(String? hint) => InputDecoration(
        hintText: hint,
        hintStyle: const TextStyle(color: _sub),
        filled: true,
        fillColor: Colors.black.withValues(alpha: 0.22),
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: _border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: _border),
        ),
      );

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final auth = Provider.of<AuthService>(context, listen: false);
    final isOwnerOrDev = auth.isDev || auth.isCeo;
    final role = auth.user?['role']?.toString().trim().toLowerCase();
    final canAssign = auth.isMod ||
        auth.isDev ||
        auth.isCeo ||
        auth.user?['is_admin'] == true ||
        role == 'admin' ||
        role == 'administrator';

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 8),
          child: Column(
            children: [
              if (isOwnerOrDev)
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    onPressed: _showCreateBadgeDialog,
                    icon: const AdaptiveIcon(Icons.add_circle_outline_rounded),
                    label: const Text('Crear insignia'),
                  ),
                ),
              if (canAssign) ...[
                const SizedBox(height: 8),
                TextField(
                  controller: _userCtrl,
                  style: const TextStyle(color: _text, fontSize: 13),
                  decoration: _inputDecoration('ID del usuario')
                      .copyWith(prefixIcon: const AdaptiveIcon(Icons.person_outline)),
                ),
              ],
            ],
          ),
        ),
        Expanded(
          child: _loading
              ? const Center(
                  child:
                      CircularProgressIndicator(color: AppTheme.primaryColor))
              : _badges.isEmpty
                  ? const Center(
                      child: Text('Todavía no hay insignias.',
                          style: TextStyle(color: _sub)))
                  : RefreshIndicator(
                      onRefresh: _load,
                      child: ListView.builder(
                        padding: const EdgeInsets.fromLTRB(14, 4, 14, 16),
                        itemCount: _badges.length,
                        itemBuilder: (context, index) {
                          final badge = _badges[index];
                          final color = badge.rarityColor;
                          final iconUrl = badge.iconUrl;
                          final isImage = iconUrl != null &&
                              (iconUrl.startsWith('http://') ||
                                  iconUrl.startsWith('https://') ||
                                  iconUrl.startsWith('/'));
                          final isEmoji =
                              iconUrl != null && iconUrl.isNotEmpty && !isImage;
                          return Container(
                            margin: const EdgeInsets.only(bottom: 9),
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: _surface,
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(
                                  color: color.withValues(alpha: 0.35)),
                            ),
                            child: Row(
                              children: [
                                CircleAvatar(
                                  radius: 22,
                                  backgroundColor:
                                      color.withValues(alpha: 0.16),
                                  child: isImage
                                      ? ClipOval(
                                          child: CachedNetworkImage(
                                            imageUrl: iconUrl,
                                            width: 44,
                                            height: 44,
                                            fit: BoxFit.cover,
                                            errorWidget: (_, __, ___) =>
                                                AdaptiveIcon(badge.icon, color: color),
                                          ),
                                        )
                                      : isEmoji
                                          ? Text(iconUrl,
                                              style:
                                                  const TextStyle(fontSize: 20))
                                          : AdaptiveIcon(badge.icon, color: color),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(badge.name,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                              color: _text,
                                              fontWeight: FontWeight.w800)),
                                      if ((badge.description ?? '').isNotEmpty)
                                        Text(badge.description!,
                                            maxLines: 2,
                                            overflow: TextOverflow.ellipsis,
                                            style: const TextStyle(
                                                color: _sub, fontSize: 11)),
                                      Text(badge.rarityLabel,
                                          style: TextStyle(
                                              color: color,
                                              fontWeight: FontWeight.w800,
                                              fontSize: 10)),
                                    ],
                                  ),
                                ),
                                if (canAssign) ...[
                                  IconButton(
                                    tooltip: 'Quitar al usuario',
                                    visualDensity: VisualDensity.compact,
                                    onPressed: () =>
                                        _assign(badge, grant: false),
                                    icon: const AdaptiveIcon(
                                        Icons.remove_circle_outline,
                                        color: Colors.redAccent),
                                  ),
                                  IconButton(
                                    tooltip: 'Conceder al usuario',
                                    visualDensity: VisualDensity.compact,
                                    onPressed: () =>
                                        _assign(badge, grant: true),
                                    icon: AdaptiveIcon(Icons.add_circle_outline,
                                        color: AppTheme.primaryColor),
                                  ),
                                ],
                                if (isOwnerOrDev)
                                  IconButton(
                                    tooltip: 'Borrar insignia',
                                    visualDensity: VisualDensity.compact,
                                    onPressed: () => _delete(badge),
                                    icon: const AdaptiveIcon(Icons.delete_outline,
                                        color: Colors.redAccent),
                                  ),
                              ],
                            ),
                          );
                        },
                      ),
                    ),
        ),
      ],
    );
  }
}
