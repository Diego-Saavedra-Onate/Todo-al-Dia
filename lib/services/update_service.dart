import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/services.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:url_launcher/url_launcher.dart';

class AppUpdateInfo {
  final String currentVersion;
  final int currentBuild;
  final String latestVersion;
  final int latestBuild;
  final String apkUrl;
  final String releaseNotes;
  final bool hasUpdate;

  AppUpdateInfo({
    required this.currentVersion,
    required this.currentBuild,
    required this.latestVersion,
    required this.latestBuild,
    required this.apkUrl,
    required this.releaseNotes,
    required this.hasUpdate,
  });
}

class UpdateService {
  final FirebaseFirestore _db = FirebaseFirestore.instance;

  Future<({String version, int build})> _getSafePackageInfo() async {
    try {
      final info = await PackageInfo.fromPlatform();
      return (
        version: info.version,
        build: int.tryParse(info.buildNumber) ?? 2,
      );
    } on MissingPluginException {
      return (version: '1.3.0', build: 2);
    }
  }

  Future<String> getInstalledVersionLabel() async {
    final pkg = await _getSafePackageInfo();
    return 'v${pkg.version} (Build ${pkg.build})';
  }

  Future<AppUpdateInfo> checkForUpdates() async {
    final pkg = await _getSafePackageInfo();

    final doc = await _db.collection('config').doc('app_version').get();
    if (!doc.exists || doc.data() == null) {
      return AppUpdateInfo(
        currentVersion: pkg.version,
        currentBuild: pkg.build,
        latestVersion: pkg.version,
        latestBuild: pkg.build,
        apkUrl: '',
        releaseNotes: '',
        hasUpdate: false,
      );
    }

    final data = doc.data()!;
    final latestBuild =
        (data['latestBuildNumber'] as num?)?.toInt() ?? pkg.build;
    final latestVersion =
        (data['latestVersionName'] as String?)?.trim() ?? pkg.version;
    final apkUrl = (data['apkUrl'] as String?)?.trim() ?? '';
    final releaseNotes =
        (data['notas'] as String?)?.trim() ??
        'Mejoras de rendimiento y nuevas funciones en TodoAlDia.';

    return AppUpdateInfo(
      currentVersion: pkg.version,
      currentBuild: pkg.build,
      latestVersion: latestVersion,
      latestBuild: latestBuild,
      apkUrl: apkUrl,
      releaseNotes: releaseNotes,
      hasUpdate: latestBuild > pkg.build && apkUrl.isNotEmpty,
    );
  }

  Future<bool> launchApkDownload(String url) async {
    final uri = Uri.tryParse(url);
    if (uri == null) return false;
    return launchUrl(uri, mode: LaunchMode.externalApplication);
  }
}
