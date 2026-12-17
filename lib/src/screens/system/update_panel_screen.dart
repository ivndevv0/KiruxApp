import 'package:flutter/foundation.dart' show defaultTargetPlatform, kIsWeb;
import 'package:flutter/material.dart';
import 'package:kirux/src/widgets/common/adaptive_icon.dart';

import '../../models/system/update_model.dart';
import '../../services/system/update_service.dart';
import '../../theme/app_theme.dart';
import '../../utils/url_helper.dart';

class UpdatePanelScreen extends StatefulWidget {
  const UpdatePanelScreen({super.key});

  @override
  State<UpdatePanelScreen> createState() => _UpdatePanelScreenState();
}

class _UpdatePanelScreenState extends State<UpdatePanelScreen>
    with WidgetsBindingObserver {
  String _currentVersion = '0.5.18';
  int _currentBuild = 6300;
  bool _loading = true;
  bool _checking = true;
  bool _hasInstallPermission = true;
  UpdateModel? _updateInfo;
  String? _checkError;

  bool get _isIOS => !kIsWeb && defaultTargetPlatform == TargetPlatform.iOS;
  bool get _isAndroid =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _initData();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && _isAndroid) {
      _refreshInstallPermission();
    }
  }

  Future<void> _initData() async {
    await Future.wait([
      _loadPackageInfo(),
      if (_isAndroid) _refreshInstallPermission(),
    ]);
    if (!_isIOS) {
      await _checkForUpdates();
    } else if (mounted) {
      setState(() => _checking = false);
    }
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

  Future<void> _refreshInstallPermission() async {
    final granted = await UpdateService.hasInstallPermission();
    if (mounted && granted != _hasInstallPermission) {
      setState(() => _hasInstallPermission = granted);
    }
  }

  Future<void> _requestInstallPermission() async {
    final granted = await UpdateService.ensureInstallPermission(
      context,
      showSnackBar: false,
    );
    if (mounted) {
      setState(() => _hasInstallPermission = granted);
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

  Future<void> _handleAndroidInstall() async {
    if (_isAndroid) {
      final granted = await UpdateService.ensureInstallPermission(context);
      if (mounted) setState(() => _hasInstallPermission = granted);
      if (!granted || !mounted) return;
    }
    if (!mounted) return;
    await UpdateService.showVersionBottomSheet(context);
  }

  bool get _hasAvailableUpdate {
    final info = _updateInfo;
    if (info == null || !info.updateAvailable) return false;
    return info.versionCode > _currentBuild ||
        UpdateModel.compareSemver(info.version, _currentVersion) > 0;
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final bgColor = colors.bg;
    final textColor = colors.text;
    final subColor = colors.subtext;
    final hasUpdate = !_isIOS && _hasAvailableUpdate;
    final info = _updateInfo;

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
        actions: [
          if (!_isIOS)
            IconButton(
              icon: AdaptiveIcon(
                Icons.refresh_rounded,
                color: _checking ? subColor.withValues(alpha: 0.4) : subColor,
              ),
              tooltip: 'Comprobar actualizaciones',
              onPressed: _checking ? null : _checkForUpdates,
            ),
          if (!_isIOS) const SizedBox(width: 4),
        ],
      ),
      body: SafeArea(
        child: SingleChildScrollView(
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
              if (_isIOS)
                Text(
                  'Para obtener la versión más reciente de Kirux para iPhone, visita kirux.eu.',
                  style: TextStyle(
                    color: subColor,
                    fontSize: 14,
                    height: 1.5,
                  ),
                )
              else if (_checking)
                Row(
                  children: [
                    SizedBox(
                      width: 14,
                      height: 14,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: colors.primary,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Text(
                      'Comprobando actualizaciones...',
                      style: TextStyle(
                        color: subColor,
                        fontSize: 14,
                        height: 1.5,
                      ),
                    ),
                  ],
                )
              else if (_checkError != null)
                Text(
                  _checkError!,
                  style: TextStyle(
                    color: subColor,
                    fontSize: 14,
                    height: 1.5,
                  ),
                )
              else if (hasUpdate && info != null) ...[
                Text(
                  'Nueva versión disponible: Kirux v${info.version} (Build ${info.versionCode}).',
                  style: TextStyle(
                    color: textColor,
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    height: 1.5,
                  ),
                ),
                if (info.changelog.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  ...info.changelog.map(
                    (item) => Padding(
                      padding: const EdgeInsets.only(bottom: 4),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '• ',
                            style: TextStyle(
                              color: colors.primary,
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          Expanded(
                            child: Text(
                              item,
                              style: TextStyle(
                                color: subColor,
                                fontSize: 13.5,
                                height: 1.45,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ] else
                Text(
                  'Tienes la versión más reciente instalada. Todo está al día.',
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
                  onPressed: _isIOS
                      ? () => UrlHelper.openUrl('https://kirux.eu')
                      : _checking
                          ? null
                          : _checkError != null
                              ? _checkForUpdates
                              : hasUpdate
                                  ? _handleAndroidInstall
                                  : _checkForUpdates,
                  style: FilledButton.styleFrom(
                    backgroundColor: colors.primary,
                    foregroundColor: colors.onPrimary,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  child: Text(
                    _isIOS
                        ? 'Ir a kirux.eu'
                        : _checking
                            ? 'Comprobando...'
                            : _checkError != null
                                ? 'Volver a comprobar'
                                : hasUpdate && info != null
                                    ? 'Descargar e instalar v${info.version}'
                                    : 'Comprobar actualizaciones',
                  ),
                ),
              ),
              if (!_isIOS && _checkError != null) ...[
                const SizedBox(height: 8),
                SizedBox(
                  width: double.infinity,
                  child: TextButton(
                    onPressed: () => UrlHelper.openUrl('https://kirux.eu'),
                    child: Text(
                      'Abrir kirux.eu',
                      style: TextStyle(
                        color: subColor,
                        fontSize: 13.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
              ],
              if (_isAndroid && !_hasInstallPermission) ...[
                const SizedBox(height: 16),
                Text(
                  'Permite instalar apps desconocidas para instalar actualizaciones directamente desde Kirux.',
                  style: TextStyle(
                    color: subColor,
                    fontSize: 13,
                    height: 1.45,
                  ),
                ),
                const SizedBox(height: 8),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    onPressed: _requestInstallPermission,
                    icon: AdaptiveIcon(
                      Icons.security_rounded,
                      size: 18,
                      color: textColor,
                    ),
                    label: const Text('Permitir instalar apps desconocidas'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: textColor,
                      side: BorderSide(color: colors.border),
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
