import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart' show defaultTargetPlatform, kIsWeb;
import 'package:kirux/src/widgets/common/adaptive_icon.dart';
import '../../models/system/update_model.dart';
import '../../theme/app_theme.dart';
import '../../utils/url_helper.dart';
import '../../services/system/update_service.dart';

class UpdatePanelScreen extends StatefulWidget {
  const UpdatePanelScreen({super.key});

  @override
  State<UpdatePanelScreen> createState() => _UpdatePanelScreenState();
}

class _UpdatePanelScreenState extends State<UpdatePanelScreen> {
  String _currentVersion = '0.5.18';
  int _currentBuild = 6300;
  bool _loading = true;
  bool _checking = true;
  UpdateModel? _updateInfo;
  String? _checkError;

  @override
  void initState() {
    super.initState();
    _initData();
  }

  Future<void> _initData() async {
    await _loadPackageInfo();
    await _checkForUpdates();
  }

  Future<void> _loadPackageInfo() async {
    try {
      final info = await UpdateService.getCurrentAppVersion();
      if (mounted) {
        setState(() {
          _currentVersion = info['version']?.toString() ?? '0.5.18';
          _currentBuild = (info['build'] as int?) ?? 6300;
          _loading = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _checkForUpdates() async {
    if (!mounted) return;
    setState(() {
      _checking = true;
      _checkError = null;
    });
    try {
      final result = await UpdateService.checkForUpdate();
      if (mounted) {
        setState(() {
          _updateInfo = result;
          _checkError = null;
          _checking = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _updateInfo = null;
          _checkError =
              'No se pudo consultar el servidor. Comprueba tu conexión y vuelve a intentarlo.';
          _checking = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final bgColor = colors.bg;
    final cardColor = colors.card;
    final borderColor = colors.border;
    final textColor = colors.text;
    final subColor = colors.subtext;

    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.iOS) {
      return Scaffold(
        backgroundColor: bgColor,
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          elevation: 0,
          scrolledUnderElevation: 0,
          leading: IconButton(
            icon: AdaptiveIcon(Icons.arrow_back_ios_new_rounded, color: textColor),
            onPressed: () => Navigator.pop(context),
          ),
          title: Text(
            'Actualizaciones',
            style: TextStyle(
              color: textColor,
              fontWeight: FontWeight.w800,
              fontSize: 20,
            ),
          ),
        ),
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Versión instalada',
                  style: TextStyle(
                    color: subColor,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  _loading
                      ? 'Cargando...'
                      : 'Kirux v$_currentVersion (Build $_currentBuild)',
                  style: TextStyle(
                    color: textColor,
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  'Para obtener la versión más reciente de Kirux para iPhone, visita kirux.eu.',
                  style: TextStyle(
                    color: subColor,
                    fontSize: 14,
                    height: 1.5,
                  ),
                ),
                const SizedBox(height: 20),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: () => UrlHelper.openUrl('https://kirux.eu'),
                    style: FilledButton.styleFrom(
                      backgroundColor: colors.primary,
                      foregroundColor: colors.onPrimary,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    child: const Text('Ir a kirux.eu'),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return Scaffold(
      backgroundColor: bgColor,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        leading: IconButton(
          icon: AdaptiveIcon(Icons.arrow_back_ios_new_rounded, color: textColor),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          'Actualizaciones',
          style: TextStyle(
              color: textColor, fontWeight: FontWeight.w800, fontSize: 20),
        ),
        actions: [
          IconButton(
            icon: AdaptiveIcon(Icons.refresh_rounded, color: colors.primary),
            tooltip: 'Comprobar actualizaciones',
            onPressed: _checking ? null : _checkForUpdates,
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: cardColor,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: borderColor),
              ),
              child: Row(
                children: [
                  Container(
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(14),
                      child: Image.asset(
                        'assets/images/favicon.png',
                        width: 48,
                        height: 48,
                        fit: BoxFit.cover,
                      ),
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Versión Instalada',
                          style: TextStyle(
                              color: subColor,
                              fontSize: 12,
                              fontWeight: FontWeight.w600),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          _loading
                              ? 'Cargando...'
                              : 'Kirux v$_currentVersion (Build $_currentBuild)',
                          style: TextStyle(
                              color: textColor,
                              fontWeight: FontWeight.w800,
                              fontSize: 16),
                        ),
                      ],
                    ),
                  ),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: colors.inputBg,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: colors.border),
                    ),
                    child: Text(
                      'INSTALADA',
                      style: TextStyle(
                        color: subColor,
                        fontWeight: FontWeight.w700,
                        fontSize: 10,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            _buildUpdateStatusCard(colors),
          ],
        ),
      ),
    );
  }

  Widget _buildUpdateStatusCard(AppColors colors) {
    final cardColor = colors.card;
    final textColor = colors.text;
    final subColor = colors.subtext;
    final publishedApkUrl =
        UpdateService.normalizeApkUrl(_updateInfo?.apkUrl);

    if (_checking) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(vertical: 36, horizontal: 20),
        decoration: BoxDecoration(
          color: cardColor,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: colors.border),
        ),
        child: Column(
          children: [
            SizedBox(
              width: 32,
              height: 32,
              child: CircularProgressIndicator(
                strokeWidth: 3,
                color: colors.primary,
              ),
            ),
            const SizedBox(height: 16),
            Text(
              'Buscando actualizaciones en el servidor...',
              style: TextStyle(
                  color: textColor, fontWeight: FontWeight.w700, fontSize: 15),
            ),
            const SizedBox(height: 4),
            Text(
              'Consultando el servidor oficial de actualizaciones',
              style: TextStyle(color: subColor, fontSize: 12),
            ),
          ],
        ),
      );
    }

    if (_checkError != null) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
          color: cardColor,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: colors.border),
        ),
        child: Column(
          children: [
            AdaptiveIcon(Icons.cloud_off_rounded,
                color: colors.subtext, size: 32),
            const SizedBox(height: 12),
            Text(
              'No se pudo comprobar',
              style: TextStyle(
                  color: textColor, fontWeight: FontWeight.w900, fontSize: 17),
            ),
            const SizedBox(height: 6),
            Text(
              _checkError!,
              textAlign: TextAlign.center,
              style: TextStyle(color: subColor, fontSize: 13, height: 1.4),
            ),
            const SizedBox(height: 16),
            OutlinedButton.icon(
              onPressed: _checking ? null : _checkForUpdates,
              icon: const AdaptiveIcon(Icons.refresh_rounded, size: 18),
              label: const Text('Volver a comprobar'),
            ),
          ],
        ),
      );
    }

    final bool isStrictlyNewer = _updateInfo != null &&
        (_updateInfo!.versionCode > _currentBuild ||
            UpdateModel.compareSemver(_updateInfo!.version, _currentVersion) >
                0);
    final hasUpdate =
        _updateInfo != null && _updateInfo!.updateAvailable && isStrictlyNewer;

    if (hasUpdate) {
      final info = _updateInfo!;
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.all(22),
        decoration: BoxDecoration(
          color: cardColor,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: colors.border),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    color: colors.inputBg,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: AdaptiveIcon(Icons.rocket_launch_rounded,
                      color: colors.primary, size: 22),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Actualización disponible',
                        style: TextStyle(
                          color: colors.primary,
                          fontWeight: FontWeight.w700,
                          fontSize: 13,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Kirux v${info.version} (Build ${info.versionCode})',
                        style: TextStyle(
                            color: textColor,
                            fontWeight: FontWeight.w800,
                            fontSize: 16),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            if (info.changelog.isNotEmpty) ...[
              Text(
                'Novedades de esta versión:',
                style: TextStyle(
                    color: colors.primary,
                    fontWeight: FontWeight.w700,
                    fontSize: 13),
              ),
              const SizedBox(height: 8),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: colors.inputBg,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: colors.border),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: info.changelog
                      .map((c) => Padding(
                            padding: const EdgeInsets.symmetric(vertical: 2),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text('• ',
                                    style: TextStyle(
                                        color: colors.primary,
                                        fontWeight: FontWeight.bold)),
                                Expanded(
                                  child: Text(
                                    c,
                                    style: TextStyle(
                                        color: textColor,
                                        fontSize: 13,
                                        height: 1.4),
                                  ),
                                ),
                              ],
                            ),
                          ))
                      .toList(),
                ),
              ),
              const SizedBox(height: 18),
            ],
            SizedBox(
              width: double.infinity,
              height: 48,
              child: ElevatedButton.icon(
                onPressed: () => UpdateService.showVersionBottomSheet(context),
                style: ElevatedButton.styleFrom(
                  backgroundColor: colors.primary,
                  foregroundColor: colors.onPrimary,
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14)),
                ),
                icon: const AdaptiveIcon(Icons.download_rounded, size: 20),
                label: Text(
                  'Descargar e Instalar v${info.version}',
                  style: const TextStyle(
                      fontWeight: FontWeight.w800, fontSize: 15),
                ),
              ),
            ),
          ],
        ),
      );
    }

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: cardColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: colors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: colors.inputBg,
              borderRadius: BorderRadius.circular(12),
            ),
            child: AdaptiveIcon(
              Icons.verified_rounded,
              color: colors.primary,
              size: 24,
            ),
          ),
          const SizedBox(height: 14),
          Text(
            'Kirux está actualizado',
            style: TextStyle(
                color: textColor, fontWeight: FontWeight.w800, fontSize: 17),
          ),
          const SizedBox(height: 6),
          Text(
            'Tienes la versión más reciente instalada (v$_currentVersion Build $_currentBuild). Todo está al día.',
            textAlign: TextAlign.start,
            style: TextStyle(color: subColor, fontSize: 13, height: 1.4),
          ),
          if (publishedApkUrl != null &&
              _updateInfo != null &&
              _updateInfo!.versionCode > 0) ...[
            const SizedBox(height: 14),
            Text(
              'APK publicada: v${_updateInfo!.version} (build ${_updateInfo!.versionCode}).',
              textAlign: TextAlign.start,
              style: TextStyle(
                color: textColor,
                fontSize: 13,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 10),
            FilledButton.icon(
              onPressed: () => UrlHelper.openUrl(publishedApkUrl),
              icon: const AdaptiveIcon(Icons.download_rounded, size: 18),
              label: Text('Descargar APK v${_updateInfo!.version}'),
              style: FilledButton.styleFrom(
                backgroundColor: colors.primary,
                foregroundColor: colors.onPrimary,
              ),
            ),
          ],
          const SizedBox(height: 18),
          OutlinedButton.icon(
            onPressed: _checking ? null : _checkForUpdates,
            style: OutlinedButton.styleFrom(
              foregroundColor: textColor,
              side: BorderSide(color: colors.border),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14)),
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
            ),
            icon: const AdaptiveIcon(Icons.refresh_rounded, size: 18),
            label: const Text(
              'Volver a comprobar',
              style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
            ),
          ),
        ],
      ),
    );
  }
}
