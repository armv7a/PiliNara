import 'dart:io' show Platform;

import 'package:collection/collection.dart';
import 'package:PiliPlus/build_config.dart';
import 'package:PiliPlus/common/constants.dart';
import 'package:PiliPlus/http/api.dart';
import 'package:PiliPlus/http/browser_ua.dart';
import 'package:PiliPlus/http/init.dart';
import 'package:PiliPlus/utils/accounts/account.dart';
import 'package:PiliPlus/utils/page_utils.dart';
import 'package:PiliPlus/utils/storage.dart';
import 'package:PiliPlus/utils/storage_key.dart';
import 'package:PiliPlus/utils/storage_pref.dart';
import 'package:device_info_plus/device_info_plus.dart';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:flutter_smart_dialog/flutter_smart_dialog.dart';
import 'package:html/parser.dart' as html;
import 'package:material_ui/material_ui.dart';

abstract final class Update {
  // 检查更新
  static Future<void> checkUpdate([bool isAuto = true]) async {
    if (kDebugMode) return;
    SmartDialog.dismiss();
    try {
      final data = await latestRelease(
        Request(),
        includePreRelease: Pref.preReleaseUpdate,
      );
      if (data == null) {
        if (!isAuto) {
          SmartDialog.showToast('已是最新版本');
        }
        return;
      }
      final bestAsset = Platform.isAndroid ? await _findBestAsset(data) : null;
      if (isCurrentVersion(data, bestAsset?['name'])) {
        if (!isAuto) {
          SmartDialog.showToast('已是最新版本');
        }
      } else if (isAuto && Pref.skipVersion == data['tag_name']) {
        // 用户已选择跳过此版本，静默忽略
      } else {
        SmartDialog.show(
          animationType: SmartAnimationType.centerFade_otherSlide,
          builder: (context) {
            final colorScheme = ColorScheme.of(context);
            Widget downloadBtn(String text, {String? ext, String? url}) =>
                TextButton(
                  onPressed: () => onDownload(data, ext: ext, url: url),
                  child: Text(text),
                );
            return AlertDialog(
              title: const Text('🎉 发现新版本 '),
              content: SizedBox(
                height: 280,
                child: SingleChildScrollView(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${data['tag_name']}',
                        style: const TextStyle(fontSize: 20),
                      ),
                      const SizedBox(height: 8),
                      Text('${data['body']}'),
                      TextButton(
                        onPressed: () => PageUtils.launchURL(
                          data['html_url'] ??
                              '${Constants.sourceCodeUrl}/releases',
                        ),
                        child: Text(
                          "查看完整发布说明",
                          style: TextStyle(color: colorScheme.primary),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              actions: [
                if (isAuto)
                  TextButton(
                    onPressed: () {
                      SmartDialog.dismiss();
                      GStorage.setting.put(
                        SettingBoxKey.skipVersion,
                        data['tag_name'],
                      );
                    },
                    child: Text(
                      '不再提醒',
                      style: TextStyle(color: colorScheme.outline),
                    ),
                  ),
                TextButton(
                  onPressed: SmartDialog.dismiss,
                  child: Text(
                    '取消',
                    style: TextStyle(color: colorScheme.outline),
                  ),
                ),
                if (Platform.isWindows) ...[
                  downloadBtn('zip', ext: 'zip'),
                  downloadBtn('exe', ext: 'exe'),
                ] else if (Platform.isLinux) ...[
                  downloadBtn('rpm', ext: 'rpm'),
                  downloadBtn('deb', ext: 'deb'),
                  downloadBtn('targz', ext: 'tar.gz'),
                ] else if (Platform.isAndroid) ...[
                  if (bestAsset != null)
                    downloadBtn(
                      '下载 APK (${bestAsset['name']})',
                      url: bestAsset['browser_download_url'],
                    )
                  else
                    downloadBtn('Github'),
                ] else
                  downloadBtn('Github'),
              ],
            );
          },
        );
      }
    } catch (e) {
      if (!isAuto) SmartDialog.showToast('检查更新失败，请检查网络后重试');
      if (kDebugMode) debugPrint('failed to check update: $e');
    }
  }

  static Future<Map?> latestRelease(
    Request request, {
    required bool includePreRelease,
  }) async {
    final options = Options(
      headers: {'user-agent': BrowserUa.mob},
      extra: {'account': const NoAccount()},
    );
    final res = await request.get(Api.latestApp, options: options);
    if (res.data case final List releases) {
      return releases.whereType<Map>().firstWhereOrNull(
        (e) =>
            e['draft'] != true &&
            (includePreRelease || e['prerelease'] != true),
      );
    }

    const base = '${Constants.sourceCodeUrl}/releases';
    Future<String> getHtml(String url) async {
      final response = await request.get<String>(
        url,
        options: options.copyWith(responseType: ResponseType.plain),
      );
      if (response.data case final String text) return text;
      throw const FormatException('Missing GitHub release page');
    }

    const path = '/${Constants.repository}/releases';
    const latest = 'a[href="$path/latest"]';
    final page = html.parse(await getHtml(base));
    final sections = page.querySelectorAll('section[data-release-anchor]');
    if (sections.isEmpty) throw const FormatException('Missing releases');
    final section = includePreRelease
        ? sections.first
        : sections.firstWhereOrNull((e) => e.querySelector(latest) != null);
    if (section == null) return null;
    final anchor = section.attributes['data-release-anchor']!;
    final tag = RegExp(r'^release-([a-zA-Z0-9][a-zA-Z0-9._+-]*)$')
        .firstMatch(anchor)?[1];
    if (tag == null) throw const FormatException('Invalid release tag');

    final fragment = html.parseFragment(
      await getHtml('$base/expanded_assets/$tag'),
    );
    final prefix = '$path/download/$tag/';
    final assets = fragment.querySelectorAll('a[href^="$prefix"]').map((link) {
      final href = link.attributes['href']!;
      return {
        'name': Uri.decodeComponent(href.substring(prefix.length)),
        'browser_download_url': 'https://github.com$href',
      };
    }).toList();
    if (assets.isEmpty) throw const FormatException('Missing release assets');
    final body = section.querySelector('[data-test-selector="body-content"]');
    final date = section.querySelector('relative-time');
    return {
      'tag_name': tag,
      'created_at': date?.attributes['datetime'],
      'body': body?.text.trim() ?? '',
      'html_url': '$base/tag/$tag',
      'assets': assets,
    };
  }

  static bool isCurrentVersion(Map release, String? assetName) {
    final match = RegExp(r'_(\d+)_arm64-v8a\.apk$').firstMatch(assetName ?? '');
    if (match != null) return BuildConfig.versionCode >= int.parse(match[1]!);
    final created = DateTime.parse(release['created_at']);
    return BuildConfig.buildTime >= created.millisecondsSinceEpoch ~/ 1000;
  }

  // 下载适用于当前系统的安装包
  static Future<void> onDownload(Map data, {String? ext, String? url}) async {
    SmartDialog.dismiss();
    if (url != null) {
      PageUtils.launchURL(url);
      return;
    }
    try {
      void download(String plat) {
        if (data['assets'].isNotEmpty) {
          for (Map<String, dynamic> i in data['assets']) {
            final String name = i['name'];
            if (name.contains(plat) &&
                (ext == null || ext.isEmpty ? true : name.endsWith(ext))) {
              PageUtils.launchURL(i['browser_download_url']);
              return;
            }
          }
          throw UnsupportedError('platform not found: $plat');
        }
      }

      if (Platform.isAndroid) {
        // 获取设备信息
        AndroidDeviceInfo androidInfo = await DeviceInfoPlugin().androidInfo;
        // [arm64-v8a]
        download(androidInfo.supportedAbis.first);
      } else {
        download(Platform.operatingSystem);
      }
    } catch (e) {
      if (kDebugMode) debugPrint('download error: $e');
      PageUtils.launchURL('${Constants.sourceCodeUrl}/releases/latest');
    }
  }

  static Future<Map<String, dynamic>?> _findBestAsset(Map data) async {
    final List assets = data['assets'] ?? [];
    if (assets.isEmpty) return null;

    if (Platform.isAndroid) {
      final AndroidDeviceInfo androidInfo =
          await DeviceInfoPlugin().androidInfo;
      final List<String> abis = androidInfo.supportedAbis;
      for (final String abi in abis) {
        final asset = assets.firstWhereOrNull(
          (e) =>
              e['name'].toString().toLowerCase().endsWith('.apk') &&
              e['name'].toString().toLowerCase().contains(abi.toLowerCase()),
        );
        if (asset != null) return asset;
      }
      // fallback to universal if available
      return assets.firstWhereOrNull(
        (e) => e['name'].toString().toLowerCase().contains('universal'),
      );
    }
    return null;
  }
}
