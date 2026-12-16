import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:kirux/src/widgets/common/adaptive_icon.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';

import '../../../models/badges/badge_model.dart';
import '../../../services/api/api_service.dart';
import '../../../services/auth/auth_service.dart';
import '../admin_theme.dart';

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
    final p = AdminPalette.of(context);
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(message),
      behavior: SnackBarBehavior.floating,
      backgroundColor: error ? p.error : p.accent,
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
    final p = AdminPalette.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: p.surface,
        surfaceTintColor: Colors.transparent,
        shape: adminDialogShape(p),
        title: Text(
          'Borrar insignia',
          style: TextStyle(color: p.text, fontWeight: FontWeight.w700, fontSize: 16),
        ),
        content: Text(
          '¿Quieres borrar «${badge.name}»? También se quitará de los usuarios que la tengan.',
          style: TextStyle(color: p.subtext, fontSize: 13.5),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: Text('Cancelar', style: TextStyle(color: p.subtext)),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: p.error,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10)),
            ),
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Borrar'),
          ),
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
        builder: (dialogContext, setDialogState) {
          final p = AdminPalette.of(dialogContext);
          return AlertDialog(
            backgroundColor: p.surface,
            surfaceTintColor: Colors.transparent,
            shape: adminDialogShape(p),
            title: Text(
              'Crear insignia',
              style: TextStyle(
                color: p.text,
                fontWeight: FontWeight.w700,
                fontSize: 16,
                letterSpacing: -0.3,
              ),
            ),
            content: SizedBox(
              width: 520,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _fieldLabel(p, 'Título'),
                    TextField(
                      controller: nameCtrl,
                      maxLength: 80,
                      style: TextStyle(color: p.text, fontSize: 13.5),
                      decoration:
                          adminInputDecoration(p, hint: 'Ej. Explorador de Kirux'),
                    ),
                    _fieldLabel(p, 'Descripción'),
                    TextField(
                      controller: descriptionCtrl,
                      maxLength: 500,
                      minLines: 2,
                      maxLines: 4,
                      style: TextStyle(color: p.text, fontSize: 13.5),
                      decoration: adminInputDecoration(
                        p,
                        hint: 'Qué representa esta insignia',
                      ),
                    ),
                    _fieldLabel(p, 'Imagen o emoji'),
                    TextField(
                      controller: iconCtrl,
                      style: TextStyle(color: p.text, fontSize: 13.5),
                      decoration:
                          adminInputDecoration(p, hint: 'Emoji o URL de imagen'),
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
                                  ScaffoldMessenger.of(dialogContext)
                                      .showSnackBar(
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
                      style: OutlinedButton.styleFrom(
                        foregroundColor: p.text,
                        side: BorderSide(color: p.border),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10)),
                      ),
                      icon: uploadingImage
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : AdaptiveIcon(Icons.upload_rounded,
                              size: 16, color: p.subtext),
                      label: Text(
                        uploadingImage
                            ? 'Subiendo imagen…'
                            : 'Subir imagen personalizada',
                        style: const TextStyle(fontSize: 12.5),
                      ),
                    ),
                    const SizedBox(height: 10),
                    _fieldLabel(p, 'Meta para desbloquear'),
                    DropdownButtonFormField<String>(
                      initialValue: requirementType,
                      isExpanded: true,
                      dropdownColor: p.surface,
                      decoration: adminInputDecoration(p),
                      style: TextStyle(color: p.text, fontSize: 13.5),
                      items: _requirementLabels.entries
                          .map((entry) => DropdownMenuItem<String>(
                                value: entry.key,
                                child: Text(entry.value,
                                    overflow: TextOverflow.ellipsis),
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
                        style: TextStyle(color: p.text, fontSize: 13.5),
                        decoration: adminInputDecoration(
                          p,
                          hint: requirementType == 'account_months'
                              ? 'Meses necesarios'
                              : 'Cantidad necesaria',
                        ),
                      ),
                    ],
                    const SizedBox(height: 10),
                    _fieldLabel(p, 'Rareza'),
                    DropdownButtonFormField<String>(
                      initialValue: rarity,
                      dropdownColor: p.surface,
                      decoration: adminInputDecoration(p),
                      style: TextStyle(color: p.text, fontSize: 13.5),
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
                    Text(
                      'Las metas no caducan.',
                      style: TextStyle(color: p.muted, fontSize: 11.5),
                    ),
                  ],
                ),
              ),
            ),
            actions: [
              TextButton(
                onPressed: submitting || uploadingImage
                    ? null
                    : () => Navigator.pop(dialogContext),
                child: Text('Cancelar', style: TextStyle(color: p.subtext)),
              ),
              FilledButton(
                onPressed: submitting || uploadingImage
                    ? null
                    : () async {
                        final name = nameCtrl.text.trim();
                        final targetText = targetCtrl.text.trim();
                        final target = targetText.isEmpty
                            ? null
                            : int.tryParse(targetText);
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
                          if (dialogContext.mounted) {
                            Navigator.pop(dialogContext);
                          }
                          await _load();
                          _message('Insignia creada.');
                        } else {
                          setDialogState(() => submitting = false);
                          _message('No se pudo crear la insignia.',
                              error: true);
                        }
                      },
                style: FilledButton.styleFrom(
                  backgroundColor: p.accent,
                  foregroundColor: p.onAccent,
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10)),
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
          );
        },
      ),
    );
    nameCtrl.dispose();
    descriptionCtrl.dispose();
    iconCtrl.dispose();
    targetCtrl.dispose();
  }

  Widget _fieldLabel(AdminPalette p, String label) => Padding(
        padding: const EdgeInsets.only(top: 10, bottom: 5),
        child: Text(
          label,
          style: TextStyle(
            color: p.subtext,
            fontSize: 12,
            fontWeight: FontWeight.w600,
          ),
        ),
      );

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final p = AdminPalette.of(context);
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
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
          child: Column(
            children: [
              if (isOwnerOrDev)
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    onPressed: _showCreateBadgeDialog,
                    style: FilledButton.styleFrom(
                      backgroundColor: p.accent,
                      foregroundColor: p.onAccent,
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12)),
                      textStyle: const TextStyle(
                          fontWeight: FontWeight.w700, fontSize: 13.5),
                    ),
                    icon: const AdaptiveIcon(Icons.add_rounded, size: 18),
                    label: const Text('Crear insignia'),
                  ),
                ),
              if (canAssign) ...[
                if (isOwnerOrDev) const SizedBox(height: 10),
                TextField(
                  controller: _userCtrl,
                  style: TextStyle(color: p.text, fontSize: 13.5),
                  decoration: adminInputDecoration(
                    p,
                    hint: 'ID del usuario para conceder o retirar...',
                    prefixIcon: Padding(
                      padding: const EdgeInsets.only(left: 12, right: 8),
                      child: AdaptiveIcon(Icons.person_outline_rounded,
                          color: p.subtext, size: 18),
                    ),
                  ).copyWith(
                    prefixIconConstraints:
                        const BoxConstraints(minWidth: 36, minHeight: 36),
                  ),
                ),
              ],
            ],
          ),
        ),
        Expanded(
          child: _loading
              ? Center(child: CircularProgressIndicator(color: p.accent))
              : _badges.isEmpty
                  ? const AdminEmptyState(
                      icon: Icons.emoji_events_outlined,
                      title: 'Todavía no hay insignias',
                      subtitle: 'Crea la primera insignia para la comunidad.',
                    )
                  : RefreshIndicator(
                      onRefresh: _load,
                      color: p.accent,
                      child: ListView.builder(
                        padding: const EdgeInsets.fromLTRB(16, 2, 16, 20),
                        itemCount: _badges.length,
                        itemBuilder: (context, index) {
                          final badge = _badges[index];
                          final color = badge.rarityColor;
                          final iconUrl = badge.iconUrl;
                          final isImage = iconUrl != null &&
                              (iconUrl.startsWith('http://') ||
                                  iconUrl.startsWith('https://') ||
                                  iconUrl.startsWith('/'));
                          final isEmoji = iconUrl != null &&
                              iconUrl.isNotEmpty &&
                              !isImage;

                          return AdminCard(
                            margin: const EdgeInsets.only(bottom: 10),
                            padding: const EdgeInsets.all(12),
                            child: Row(
                              children: [
                                CircleAvatar(
                                  radius: 22,
                                  backgroundColor:
                                      color.withValues(alpha: 0.14),
                                  child: isImage
                                      ? ClipOval(
                                          child: CachedNetworkImage(
                                            imageUrl: iconUrl,
                                            width: 44,
                                            height: 44,
                                            fit: BoxFit.cover,
                                            errorWidget: (_, __, ___) =>
                                                AdaptiveIcon(badge.icon,
                                                    color: color),
                                          ),
                                        )
                                      : isEmoji
                                          ? Text(iconUrl,
                                              style:
                                                  const TextStyle(fontSize: 20))
                                          : AdaptiveIcon(badge.icon,
                                              color: color),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        children: [
                                          Flexible(
                                            child: Text(
                                              badge.name,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: TextStyle(
                                                color: p.text,
                                                fontWeight: FontWeight.w700,
                                                fontSize: 14,
                                              ),
                                            ),
                                          ),
                                          const SizedBox(width: 6),
                                          AdminStatusPill(
                                            label: badge.rarityLabel,
                                            color: color,
                                          ),
                                        ],
                                      ),
                                      if ((badge.description ?? '')
                                          .isNotEmpty) ...[
                                        const SizedBox(height: 3),
                                        Text(
                                          badge.description!,
                                          maxLines: 2,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            color: p.subtext,
                                            fontSize: 11.5,
                                            height: 1.3,
                                          ),
                                        ),
                                      ],
                                    ],
                                  ),
                                ),
                                if (canAssign) ...[
                                  IconButton(
                                    tooltip: 'Quitar al usuario',
                                    visualDensity: VisualDensity.compact,
                                    onPressed: () =>
                                        _assign(badge, grant: false),
                                    icon: AdaptiveIcon(
                                      Icons.remove_circle_outline,
                                      color: p.error,
                                      size: 20,
                                    ),
                                  ),
                                  IconButton(
                                    tooltip: 'Conceder al usuario',
                                    visualDensity: VisualDensity.compact,
                                    onPressed: () =>
                                        _assign(badge, grant: true),
                                    icon: AdaptiveIcon(
                                      Icons.add_circle_outline,
                                      color: p.accent,
                                      size: 20,
                                    ),
                                  ),
                                ],
                                if (isOwnerOrDev)
                                  IconButton(
                                    tooltip: 'Borrar insignia',
                                    visualDensity: VisualDensity.compact,
                                    onPressed: () => _delete(badge),
                                    icon: AdaptiveIcon(
                                      Icons.delete_outline,
                                      color: p.error,
                                      size: 20,
                                    ),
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
