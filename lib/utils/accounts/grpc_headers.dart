import 'dart:convert';

import 'package:PiliPlus/common/constants.dart';
import 'package:PiliPlus/grpc/bilibili/metadata.pb.dart';
import 'package:PiliPlus/grpc/bilibili/metadata/device.pb.dart';
import 'package:PiliPlus/grpc/bilibili/metadata/fawkes.pb.dart';
import 'package:PiliPlus/grpc/bilibili/metadata/locale.pb.dart';
import 'package:PiliPlus/grpc/bilibili/metadata/network.pb.dart' as network;
import 'package:PiliPlus/utils/accounts/account.dart';
import 'package:PiliPlus/utils/utils.dart';

abstract final class GrpcHeaders {
  static const _biliChannel = 'master';
  static const _mobiApp = 'android_hd';
  static const _device = 'android';

  static String get _traceId => Constants.traceId;
  static String get _sessionId => Utils.generateRandomString(8);

  static final Map<String, String> _base = {
    'grpc-encoding': 'gzip',
    'gzip-accept-encoding': 'gzip,identity',
    'x-bili-gaia-vtoken': '',
    'x-bili-aurora-zone': '',
    'x-bili-trace-id': _traceId,
    'bili-http-engine': 'cronet',
    // 'te': 'trailers', // dio not supported
    'x-bili-network-bin': base64Encode(
      network.Network(type: network.NetworkType.WIFI).writeToBuffer(),
    ),
    'x-bili-locale-bin': base64Encode(
      Locale(
        cLocale: LocaleIds(language: 'zh', region: 'CN', script: 'Hans'),
        sLocale: LocaleIds(language: 'zh', region: 'CN', script: 'Hans'),
        timezone: 'Asia/Shanghai',
      ).writeToBuffer(),
    ),
    'x-bili-exps-bin': '',
  };

  static String get fawkes => _fawkes(_mobiApp);

  static String _fawkes(String mobiApp) => base64Encode(
    FawkesReq(
      appkey: mobiApp,
      env: 'prod',
      sessionId: _sessionId,
    ).writeToBuffer(),
  );

  static Map<String, String> newHeaders(Account account, {bool mobile = false}) {
    final mobiApp = mobile ? 'android' : _mobiApp;
    final build = mobile ? 8430300 : 2001100;
    return {
      ..._base,
      'user-agent': mobile ? Constants.userAgentApp : Constants.userAgent,
      if (account.accessKey != null)
        'authorization': 'identify_v1 ${account.accessKey}',
      'buvid': account.buvid,
      'x-bili-fawkes-req-bin': _fawkes(mobiApp),
      'x-bili-device-bin': base64Encode(
        Device(
          appId: mobile ? 1 : 5,
          build: build,
          buvid: account.buvid,
          mobiApp: mobiApp,
          platform: _device,
          channel: _biliChannel,
          brand: _device,
          model: _device,
          osver: '15',
          versionName: mobile ? '8.43.0' : '2.0.1',
        ).writeToBuffer(),
      ),
      'x-bili-metadata-bin': base64Encode(
        Metadata(
          accessKey: account.accessKey,
          mobiApp: mobiApp,
          device: _device,
          build: build,
          channel: _biliChannel,
          buvid: account.buvid,
          platform: _device,
        ).writeToBuffer(),
      ),
    };
  }
}
