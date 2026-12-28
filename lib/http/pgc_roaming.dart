import 'dart:convert';

import 'package:PiliPlus/build_config.dart';
import 'package:PiliPlus/common/constants.dart';
import 'package:PiliPlus/http/constants.dart';
import 'package:PiliPlus/http/loading_state.dart';
import 'package:PiliPlus/models/common/video/base_quality.dart';
import 'package:PiliPlus/models/search/result.dart';
import 'package:PiliPlus/models/video/play/url.dart';
import 'package:PiliPlus/models_new/pgc/pgc_info_model/result.dart';
import 'package:PiliPlus/models_new/video/video_play_info/data.dart';
import 'package:PiliPlus/models_new/video/video_play_info/subtitle_info.dart';
import 'package:PiliPlus/utils/accounts.dart';
import 'package:PiliPlus/utils/app_sign.dart';
import 'package:PiliPlus/utils/em.dart';
import 'package:PiliPlus/utils/id_utils.dart';
import 'package:PiliPlus/utils/parse_int.dart';
import 'package:PiliPlus/utils/storage.dart';
import 'package:PiliPlus/utils/storage_key.dart';
import 'package:PiliPlus/utils/storage_pref.dart';
import 'package:dio/dio.dart';
import 'package:hive_ce/hive.dart' show Box;

class PgcRoaming {
  static const areas = {'cn': '中国大陆', 'hk': '香港', 'tw': '台湾', 'th': '泰国/东南亚'};
  static final _thaiSeasonUri = RegExp(r'^bstar://bangumi/season/(\d+)');
  static final _serverUrl = RegExp(
    r'^(?:https://)?[a-zA-Z0-9-]+(?:\.[a-zA-Z0-9-]+)*(?::\d{1,5})?/?$',
  );
  static final _coverUrl = RegExp(
    r'^(?:https?:)?//[a-z0-9.-]+\.(?:hdslb|biliimg|bstarstatic)\.com/',
    caseSensitive: false,
  );
  static final instance = PgcRoaming(
    Dio(
      BaseOptions(
        connectTimeout: const Duration(seconds: 5),
        receiveTimeout: const Duration(seconds: 8),
        followRedirects: false,
        headers: {'user-agent': Constants.userAgentApp},
        responseType: ResponseType.plain,
      ),
    ),
    routeCache: GStorage.localCache,
    accessKeyFor: (area, origin) {
      final account = Accounts.main;
      if (!account.isLogin) return null;
      return _trusted(area, origin) ? account.accessKey : null;
    },
  );

  PgcRoaming(this._client, {this.accessKeyFor, this.routeCache});

  final Dio _client;
  final Box<dynamic>? routeCache;
  final String? Function(String area, String origin)? accessKeyFor;
  final _preferred = <int, String>{};
  final _restricted = <int>{};

  static bool _trusted(String area, String origin) => Pref.isPgcServerTrusted(
    area,
    origin,
    Accounts.main.mid,
    Accounts.video.mid,
  );

  static String? serverOrigin(String input) {
    final value = input.trim();
    if (!_serverUrl.hasMatch(value)) return null;
    final uri = Uri.tryParse(
      value.startsWith('https://') ? value : 'https://$value',
    );
    if (uri == null || uri.host.isEmpty || uri.port < 1 || uri.port > 65535) {
      return null;
    }
    return uri.origin;
  }

  static bool _limited(Object? error) {
    if (error is! Map) return false;
    if (error['code'] == 6002003 || error['type'] == 'area_limit') return true;
    final message = error['message'] ?? error['msg'];
    return message is String &&
        RegExp(
          r'地区|地區|区域限制|區域限制|area_limit|region restricted',
          caseSensitive: false,
        ).hasMatch(message);
  }

  void _rememberSeason(int id, Map season) {
    final limit = safeToInt(season['rights']?['area_limit']);
    if (limit == 1) {
      _restricted.add(id);
    } else if (limit == 0) {
      _restricted.remove(id);
    }
    final title = season['title'] ?? season['season_title'] ?? '';
    if (RegExp('[仅僅].*(东南亚|東南亞)').hasMatch(title)) {
      _preferred[id] ??= 'th';
    } else if (RegExp('[仅僅].*[台臺]').hasMatch(title)) {
      _preferred[id] ??= 'tw';
    } else if (RegExp('[仅僅].*港').hasMatch(title)) {
      _preferred[id] ??= 'hk';
    }
  }

  static bool _hasEpisodes(Object? section) {
    if (section case {'episodes': final List episodes}) {
      return episodes.whereType<Map>().any(
        (e) => (safeToInt(e['aid']) ?? 0) > 0 && (safeToInt(e['cid']) ?? 0) > 0,
      );
    }
    return false;
  }

  bool needsSeason(Map response) {
    if (response['code'] != 0) {
      return response['code'] == -404 || _limited(response);
    }
    final result = response['result'];
    if (result is! Map) return false;
    if (safeToInt(result['season_id']) case final id?) {
      _rememberSeason(id, result);
    }
    return safeToInt(result['rights']?['area_limit']) == 1 ||
        !_hasEpisodes(result);
  }

  bool needsPlay(Map response, int? seasonId) {
    if (response['code'] != 0) {
      return _limited(response) ||
          (_restricted.contains(seasonId) &&
              (response['code'] == -404 || response['code'] == -400));
    }
    final data = response['data'] ?? response['result'];
    if (data is! Map || data.isEmpty) return false;
    if (_flag(data['arc']?['is_drm'])) return false;
    final video = data['video_info'];
    if (video case {'dash': {'video': [_, ...]}} || {'durl': [_, ...]}) {
      return false;
    }
    final reason = data['not_playable_reason'];
    final view = data['view_info'] ?? data['supplement']?['view_info'];
    final dialog = view?['dialog'];
    final endDialog = view?['end_page']?['dialog'];
    if (reason != null || dialog != null || endDialog != null) {
      return _limited(reason) || _limited(dialog) || _limited(endDialog);
    }
    return video == null || (video is Map && video.isEmpty);
  }

  Future<Map<String, dynamic>?> _get(
    String url,
    Map<String, dynamic>? params, {
    bool roaming = false,
  }) async {
    try {
      if (params != null) {
        if (params['mobi_app'] == 'bstar_a') {
          AppSign.appSign(
            params,
            appkey: '7d089525d3611b1c',
            appsec: 'acd495b248ec528c2eed1e862d393126',
          );
        } else {
          AppSign.appSign(params);
        }
        final sign = params.remove('sign');
        url = '$url?${AppSign.makeQuery(params)}&sign=$sign';
      }
      final response = await _client.get(
        url,
        options: roaming
            ? Options(
                headers: {
                  'build': '${BuildConfig.versionCode}',
                  'x-from-biliroaming': BuildConfig.versionName,
                  'platform-from-biliroaming': params?['mobi_app'] ?? 'android',
                },
              )
            : null,
      );
      var data = response.data;
      if (data is String) {
        if (url.startsWith('${HttpString.baseUrl}/bangumi/')) {
          final match = RegExp(
            r'window\.__INITIAL_STATE__\s*=\s*(\{.*?\})\s*;',
            dotAll: true,
          ).firstMatch(data);
          if (match == null) return null;
          data = match[1]!;
        }
        data = jsonDecode(data);
      }
      if (data is Map<String, dynamic>) return data;
    } on DioException {
      return null;
    } on FormatException {
      return null;
    }
    return null;
  }

  static Map<String, dynamic> _params([String? area]) => {
    'area': ?area,
    'build': area == 'th' ? 1001310 : 8430300,
    'device': 'android',
    'mobi_app': area == 'th' ? 'bstar_a' : 'android',
    'platform': 'android',
  };

  Future<Map<String, dynamic>?> _serverRequest(
    String origin,
    String path,
    String area,
    Map<String, dynamic> params,
  ) {
    final key = accessKeyFor?.call(area, origin) ?? '';
    return _get('$origin$path', {
      ..._params(area),
      ...params,
      'access_key': ?RegExp(r'^[a-fA-F0-9]{32}').stringMatch(key),
    }, roaming: true);
  }

  static String _error(Map? result) => switch (result?['code']) {
    -101 => '请登录主账号或重新保存服务器地址',
    61000 => '主账号登录已失效，请重新登录',
    -10403 when _limited(result) => '该线路所在地区不可观看',
    -10403 => '该线路不允许播放（-10403）',
    -3 => '请求校验失败',
    0 => '无可用音视频流',
    int code => '错误 $code',
    _ => '服务器无响应或格式错误',
  };

  Future<SearchPgcData?> search({
    required String area,
    required bool movie,
    required String keyword,
    required int page,
  }) async {
    final host = serverOrigin(Pref.pgcServers[area] ?? '');
    if (!Pref.enablePgcRoaming || host == null || !_trusted(area, host)) {
      return null;
    }
    final path = area == 'th'
        ? '/intl/gateway/v2/app/search/type'
        : '/x/v2/search/type';
    final result = await _serverRequest(host, path, area, {
      if (area == 'th') ...{
        's_locale': 'zh_SG',
        'c_locale': 'zh_SG',
        'sim_code': '52004',
        'lang': 'hans',
      } else
        'build': 6400000,
      'type': movie ? 8 : 7,
      'keyword': keyword,
      'pn': page,
      'ps': SearchNumData.pageSize,
      'qn': 80,
      'fnval': 4048,
      'fnver': 0,
    });
    if (result?['code'] != 0) return null;
    final data = result?['data'] ?? result?['result'];
    if (data is! Map || data['items'] is! List) return null;
    final list = <SearchPgcItemModel>[];
    for (final item in (data['items'] as List).whereType<Map>()) {
      if (item['badge'] == '公告') continue;
      final id =
          safeToInt(item['season_id']) ??
          safeToInt(_thaiSeasonUri.firstMatch('${item['uri']}')?[1]);
      final title = item['title'];
      if (id == null || id <= 0 || title is! String || title.isEmpty) continue;
      final cover = item['cover'];
      list.add(
        SearchPgcItemModel(
          sourceArea: area,
          seasonId: id,
          title: Em.regTitle(title),
          cover: cover is String && _coverUrl.hasMatch(cover) ? cover : null,
          seasonTypeName: item['season_type_name']?.toString(),
          areas: item['area']?.toString(),
          styles: (item['style'] ?? item['label'] ?? item['styles'])
              ?.toString(),
          pubtime: safeToInt(item['ptime']),
          mediaScore: {'score': item['rating']},
        ),
      );
    }
    return SearchPgcData(
      list: list,
      numResults: safeToInt(data['total']) ?? list.length,
      pages: safeToInt(data['pages']),
    );
  }

  Future<Map<String, dynamic>?> _section(int id) => _get(
    '${HttpString.apiBaseUrl}/pgc/web/season/section?season_id=$id',
    null,
  );

  Future<PgcInfoModel?> season({
    required Map<String, String> servers,
    Map<String, dynamic>? original,
    Object? seasonId,
    Object? epId,
  }) async {
    var sid = safeToInt(seasonId ?? original?['season_id']);
    if (sid != null && sid <= 0) sid = null;
    final ep = safeToInt(epId);
    if (sid == null && (ep ?? 0) <= 0) return null;
    final appRequest = _get('${HttpString.apiBaseUrl}/pgc/view/v2/app/season', {
      ..._params(),
      'season_id': ?sid,
      if (sid == null) 'ep_id': ep,
    });
    final sectionRequest = sid == null ? null : _section(sid);
    final app = await appRequest;
    Map<String, dynamic>? detail;
    if (app case {'code': 0, 'data': final Map<String, dynamic> data}) {
      if (sid == null || safeToInt(data['season_id']) == sid) detail = data;
    }
    final modules = detail?['modules'];
    if (!_hasEpisodes(original) &&
        !_hasEpisodes(detail) &&
        !(modules is List &&
            modules.whereType<Map>().any((m) => _hasEpisodes(m['data'])))) {
      final media = safeToInt(original?['media_id'] ?? detail?['media_id']);
      final path = media != null
          ? 'media/md$media'
          : sid != null
          ? 'play/ss$sid'
          : 'play/ep$ep';
      final state = await _get('${HttpString.baseUrl}/bangumi/$path', null);
      if (state?['mediaInfo'] case final Map<String, dynamic> web) {
        final id = safeToInt(web['season_id'] ?? web['ssId']);
        if (id != null && (sid == null || sid == id)) {
          detail = {
            ...?detail,
            ...web,
            'season_id': id,
            'episodes': state?['epList'] ?? web['episodes'],
          };
        }
      }
    }
    final id = sid ?? safeToInt(detail?['season_id']);
    final raw = <String, dynamic>{
      ...?detail,
      if (original != null) ...{
        for (final entry in original.entries)
          if (entry.value != null && entry.value != '') entry.key: entry.value,
        if (detail?['episodes'] case final List appEpisodes)
          'episodes': [
            if (original['episodes'] case final List webEpisodes)
              ...webEpisodes,
            ...appEpisodes,
          ],
        if (detail?['rights'] case final Map rights)
          'rights': {
            ...rights,
            if (original['rights'] case final Map webRights) ...webRights,
          },
      },
    };
    if (id != null && id > 0) {
      raw['season_id'] = id;
      final parts = await (sectionRequest ?? _section(id));
      if (parts case {'code': 0, 'result': final Map result}) {
        if (result['main_section'] case final Map main) {
          raw['main_section'] = main;
        }
        raw['extra_sections'] = result['section'];
      }
    }
    final info = _season(raw, sid, ep: sid == null ? ep : null);
    if (info != null || !servers.containsKey('th')) return info;
    final thai = (await thaiSeason(
      server: servers['th'],
      seasonId: sid,
      epId: ep,
    )).dataOrNull;
    if (thai != null && sid != null) _preferred[sid] = 'th';
    return thai;
  }

  Future<LoadingState<PgcInfoModel>> thaiSeason({
    required String? server,
    Object? seasonId,
    Object? epId,
  }) async {
    final th = serverOrigin(server ?? '');
    if (th == null) return const Error('请先配置泰区解析服务器');
    final sid = safeToInt(seasonId);
    final ep = safeToInt(epId);
    if ((sid ?? 0) <= 0 && (ep ?? 0) <= 0) {
      return const Error('缺少泰区剧集编号');
    }
    final result = await _serverRequest(
      th,
      '/intl/gateway/v2/ogv/view/app/season',
      'th',
      {
        'build': 1080003,
        's_locale': 'zh_SG',
        'season_id': sid ?? 0,
        'ep_id': ep ?? 0,
      },
    );
    if (result?['code'] != 0) return Error(_error(result));
    final info = _season(
      result?['result'] ?? result?['data'],
      sid,
      ep: ep,
      international: true,
    );
    if (info == null) return const Error('泰区番剧暂无可用剧集');
    return Success(info);
  }

  static SubtitleInfo? _thaiSubtitles(Object? raw) {
    if (raw is Map) raw = raw['subtitles'] ?? raw['list'];
    if (raw is! List) return null;
    final tracks = <Map<String, dynamic>>[];
    final seen = <String>{};
    for (final track in raw.whereType<Map>()) {
      final lan =
          track['key'] ?? track['lan'] ?? track['lang_key'] ?? track['langKey'];
      final url = track['url'] ?? track['subtitle_url'] ?? track['subtitleUrl'];
      if (lan is! String || lan.isEmpty || url is! String) continue;
      final uri = Uri.tryParse(url);
      if (uri == null ||
          uri.userInfo.isNotEmpty ||
          !const {'', 'http', 'https'}.contains(uri.scheme) ||
          !const [
            '.bstarstatic.com',
            '.hdslb.com',
            '.biliintl.com',
            '.bilivideo.com',
          ].any(uri.host.endsWith)) {
        continue;
      }
      final normalized = uri.replace(scheme: 'https').toString();
      if (!seen.add(normalized)) continue;
      tracks.add({
        'id': safeToInt(track['id']),
        'lan': lan,
        'lan_doc': track['title'] ?? track['lan_doc'] ?? track['lang'] ?? lan,
        'subtitle_url': normalized,
        if (_flag(track['is_machine'] ?? track['isMachine']) ||
            _flag(track['type']))
          'type': 1,
      });
    }
    return tracks.isEmpty ? null : SubtitleInfo.fromJson({'subtitles': tracks});
  }

  Future<LoadingState<PlayInfoData>> thaiPlayInfo({
    required String? server,
    required int epId,
    SubtitleInfo? embedded,
    LoadingState<PlayInfoData>? original,
  }) async {
    if (original?.dataOrNull?.subtitle?.subtitles?.isNotEmpty == true) {
      return original!;
    }
    final th = serverOrigin(server ?? '');
    if (embedded?.subtitles?.isNotEmpty != true && th != null && epId > 0) {
      final result = await _get(
        '$th/intl/gateway/v2/app/subtitle?ep_id=$epId',
        null,
        roaming: true,
      );
      if (result?['code'] == 0) {
        embedded = _thaiSubtitles(
          result?['data'] ?? result?['result'] ?? result,
        );
      }
    }
    if (embedded == null && original != null) return original;
    return Success(
      (original?.dataOrNull ?? PlayInfoData())..subtitle = embedded,
    );
  }

  PgcInfoModel? _season(
    dynamic raw,
    int? sid, {
    int? ep,
    bool international = false,
  }) {
    if (raw is! Map<String, dynamic>) return null;
    final id = safeToInt(raw['season_id']);
    if (id == null || id <= 0 || (sid != null && sid != id)) return null;
    try {
      final modules = (raw['modules'] as List? ?? []).whereType<Map>().where(
        (m) => m['data'] is Map,
      );
      final subtitles = <int, SubtitleInfo>{};
      final seen = <int>{};
      List<Map<String, dynamic>> collect(dynamic list) {
        final items = <Map<String, dynamic>>[];
        if (list is! List) return items;
        for (final e in list.whereType<Map>()) {
          final ep = safeToInt(e['ep_id'] ?? e['id'] ?? e['epId']);
          if (ep == null || ep <= 0) continue;
          final tracks = _thaiSubtitles(e['subtitles'] ?? e['subtitle']);
          if (tracks != null) subtitles[ep] = tracks;
          var aid = safeToInt(e['aid']) ?? 0;
          var cid = safeToInt(e['cid']) ?? 0;
          if (international && aid == 0) aid = id;
          if (international && cid == 0) cid = ep;
          if (aid <= 0 || cid <= 0 || !seen.add(ep)) continue;
          items.add({
            'badge': international && safeToInt(e['status']) == 13
                ? '泰区会员'
                : e['badge']?.toString(),
            'ep_id': ep,
            'id': ep,
            'aid': aid,
            'cid': cid,
            'bvid': IdUtils.av2bv(aid),
            'title': '${e['title'] ?? e['index'] ?? items.length + 1}',
            'pub_time': safeToInt(e['pub_time'] ?? e['release_date']) ?? 0,
            'long_title':
                '${e['long_title'] ?? e['index_title'] ?? e['indexTitle'] ?? ''}',
            'show_title': (e['show_title'] ?? e['title'])?.toString(),
            'duration': safeToInt(e['duration']),
            'play': safeToInt(e['play']),
            for (final key in [
              'cover',
              'from',
              'link',
              'share_copy',
              'share_url',
            ])
              if (e[key] is String) key: e[key],
            if (e['dimension'] is Map<String, dynamic>)
              'dimension': e['dimension'],
          });
        }
        return items;
      }

      final episodes = [
        ...collect(raw['episodes']),
        for (final m in modules)
          if (m['style'] != 'section' && m['style'] != 'prevue')
            ...collect(m['data']['episodes']),
        ...collect(raw['main_section']?['episodes']),
      ];
      final sections = <Map<String, dynamic>>[];
      for (final group in [
        raw['section'],
        raw['extra_sections'],
        raw['prevueSection'],
        raw['prevue_section'],
        for (final m in modules)
          if (m['style'] == 'section' || m['style'] == 'prevue')
            {'title': m['title'], ...m['data'] as Map},
      ]) {
        for (final section
            in (group is List ? group : [group]).whereType<Map>()) {
          final items = collect(section['episodes']);
          if (items.isNotEmpty) {
            sections.add({
              'title': section['title']?.toString() ?? '其他',
              'episodes': items,
            });
          }
        }
      }
      if (seen.isEmpty || (ep != null && ep > 0 && !seen.contains(ep))) {
        return null;
      }
      final seasons = <int, Map<String, dynamic>>{};
      for (final list in [
        raw['seasons'],
        raw['series']?['seasons'],
        for (final m in modules) m['data']['seasons'],
      ]) {
        if (list is! List) continue;
        for (final season in list.whereType<Map>()) {
          final seasonId = safeToInt(season['season_id']);
          final title = season['season_title'] ?? season['title'];
          if (seasonId == null ||
              seasonId <= 0 ||
              title is! String ||
              title.isEmpty) {
            continue;
          }
          seasons[seasonId] = {
            'season_id': seasonId,
            'season_title': title,
            'media_id': safeToInt(season['media_id']),
          };
        }
      }
      final newest = raw['new_ep'] ?? raw['newest_ep'];
      final info =
          PgcInfoModel.fromJson({
              'season_id': id,
              'title': raw['title'] ?? raw['season_title'] ?? '',
              'type': safeToInt(raw['type'] ?? raw['season_type']),
              'cover': raw['cover'] ?? episodes.firstOrNull?['cover'] ?? '',
              'evaluate': raw['evaluate'] ?? raw['desc'] ?? '',
              'media_id': safeToInt(raw['media_id']),
              'stat': raw['stat'] ?? const <String, dynamic>{},
              'rights': raw['rights'],
              if (!international) 'user_status': raw['user_status'],
              if (raw['areas'] case final List areas)
                'areas': [
                  for (final area in areas)
                    if (area case {'name': final String name}) {'name': name},
                ],
              if (raw['rating'] case {'score': final num score})
                'rating': {'score': score},
              if (raw['actors'] is String) 'actors': raw['actors'],
              if (raw['season_title'] is String)
                'season_title': raw['season_title'],
              'new_ep': {
                'title':
                    '${newest?['title'] ?? newest?['index'] ?? episodes.lastOrNull?['title'] ?? ''}',
                'desc': newest?['desc'] ?? '共${episodes.length}话',
              },
              'publish': {
                'pub_time_show': raw['publish']?['pub_time_show'] ?? '',
              },
              'episodes': episodes,
              'section': sections,
              'seasons': seasons.values.toList(),
            })
            ..isThai = international
            ..thaiSubtitles = subtitles;
      if (!international) _rememberSeason(id, raw);
      return info;
    } on TypeError {
      return null;
    } on NoSuchMethodError {
      return null;
    }
  }

  Future<LoadingState<PlayUrlModel>> play({
    required Map<String, String> servers,
    required int? seasonId,
    required int epId,
    required int cid,
    required int qn,
    bool thai = false,
  }) async {
    final prefix = thai
        ? '${LocalCacheKey.pgcRoute}.th'
        : LocalCacheKey.pgcRoute;
    final keys = [
      if (epId > 0) '$prefix.ep$epId',
      if (seasonId != null && seasonId > 0) '$prefix.ss$seasonId',
    ];
    final cache = routeCache?.isOpen == true ? routeCache : null;
    final cached = keys
        .map((key) => cache?.get(key))
        .whereType<String>()
        .where((area) => servers.containsKey(area) && areas.containsKey(area))
        .toSet();
    final preferred = cached.firstOrNull ?? _preferred[seasonId];
    final order = thai
        ? const {'th'}
        : {
            ?preferred,
            ...cached,
            if (preferred == 'tw') 'hk',
            if (preferred == 'hk') 'tw',
            ...areas.keys,
          };
    final failed = <String>[];
    for (final area in order) {
      final host = serverOrigin(servers[area] ?? '');
      if (host == null) continue;
      final path = area == 'th'
          ? '/intl/gateway/v2/ogv/playurl'
          : '/pgc/player/api/playurl';
      final result = await _serverRequest(host, path, area, {
        'cid': cid,
        'ep_id': epId,
        'qn': qn,
        'fnval': 4048,
        'fnver': 0,
        'fourk': 1,
        'force_host': 2,
        'module': 'pgc',
        'otype': 'json',
      });
      final data = result?['code'] == 0 ? _playData(result!, host) : null;
      if (data == null) {
        failed.add('${areas[area]}：${_error(result)}');
        continue;
      }
      data.roamingArea = area;
      if (!thai && seasonId != null) _preferred[seasonId] = area;
      if (cache != null) {
        try {
          final changes = {
            for (final key in keys)
              if (cache.get(key) != area) key: area,
          };
          if (changes.isNotEmpty) await cache.putAll(changes);
        } catch (_) {}
      }
      return Success(data);
    }
    return Error(
      failed.isEmpty
          ? '该番剧受区域限制，请在「其它设置」配置解析服务器'
          : '番剧解析失败\n${failed.join('\n')}',
    );
  }

  static bool _flag(Object? value) => value == true || safeToInt(value) == 1;

  static List<String> _urls(Map item, String server) {
    if ((item['widevine_pssh'] ?? item['widevinePssh'])?.isNotEmpty == true ||
        (item['bilidrm_uri'] ?? item['bilidrmUri'])?.isNotEmpty == true) {
      return [];
    }
    return [
      item['base_url'] ?? item['baseUrl'] ?? item['url'],
      if ((item['backup_url'] ?? item['backupUrl']) case final List backups)
        ...backups,
    ].whereType<String>().where((url) {
      final uri = Uri.tryParse(url);
      return uri != null &&
          (uri.scheme == 'https' || uri.scheme == 'http') &&
          uri.userInfo.isEmpty &&
          uri.host.isNotEmpty &&
          (uri.origin == server ||
              uri.host.endsWith('.bilivideo.com') ||
              uri.host.endsWith('.bilivideo.cn') ||
              uri.host.endsWith('.bilivideo.net') ||
              uri.host.endsWith('.akamaized.net') ||
              uri.host.endsWith('.bstarstatic.com') ||
              uri.host.endsWith('.biliintl.com'));
    }).toList();
  }

  static FormatItem _format(VideoQuality quality, {List<String>? codecs}) =>
      FormatItem(
        quality: quality.code,
        newDesc: quality.desc,
        displayDesc: quality.shortDesc,
        codecs: codecs,
      );

  static PlayUrlModel? _segments(
    Map info,
    String server,
    List parts,
    int? quality,
  ) {
    if (parts.isEmpty || quality == null || quality <= 0) return null;
    final segments = <Durl>[];
    var duration = 0;
    for (final part in parts) {
      if (part is! Map) return null;
      final urls = _urls(part, server);
      final length = safeToInt(part['length']) ?? 0;
      if (urls.isEmpty || (parts.length > 1 && length <= 0)) return null;
      duration += length;
      segments.add(
        Durl(
          order: safeToInt(part['order']) ?? segments.length + 1,
          length: length,
          size: safeToInt(part['size']),
          url: urls.first,
          backupUrl: urls.skip(1).toList(),
        ),
      );
    }
    segments.sort((a, b) => a.order!.compareTo(b.order!));
    return PlayUrlModel.fromJson({
        'quality': quality,
        'format': info['format']?.toString() ?? '',
        'timelength':
            safeToInt(info['timelength'] ?? info['timeLength']) ?? duration,
        'accept_quality': [quality],
        'clip_info_list': info['clip_info_list'],
      })
      ..supportFormats = [_format(VideoQuality.fromCode(quality))]
      ..durl = segments;
  }

  static PlayUrlModel? _playData(Map<String, dynamic> response, String server) {
    try {
      final result = response['result'] is Map
          ? response['result']
          : response['data'] ?? response;
      if (result is! Map) return null;
      final info = result['video_info'] ?? result['videoInfo'] ?? result;
      if (info is! Map) return null;
      for (final layer in [response, result, info]) {
        if (_flag(layer['is_drm'] ?? layer['isDrm']) ||
            _flag(layer['is_preview'] ?? layer['isPreview'])) {
          return null;
        }
      }
      final dash = info['dash'];
      final streams = info['stream_list'] ?? info['streamList'];
      PlayUrlModel? fallback() {
        final quality = safeToInt(info['quality'] ?? result['quality']);
        if (info['durl'] case final List parts) {
          final model = _segments(info, server, parts, quality);
          if (model != null) return model;
        }
        if (streams is List) {
          for (final stream in streams.whereType<Map>()) {
            final segments = stream['segment_video'] ?? stream['segmentVideo'];
            if (segments?['segment'] case final List parts) {
              final meta = stream['stream_info'] ?? stream['streamInfo'];
              final model = _segments(
                info,
                server,
                parts,
                safeToInt(meta?['quality']) ?? quality,
              );
              if (model != null) return model;
            }
          }
        }
        return null;
      }

      final audio = <AudioItem>[];
      for (final item
          in (dash?['audio'] ?? info['dash_audio'] ?? info['dashAudio'] ?? [])
              as List) {
        if (item is! Map) continue;
        final urls = _urls(item, server);
        final id = safeToInt(item['id']);
        if (urls.isEmpty || id == null) continue;
        audio.add(
          AudioItem(
            id: id,
            baseUrl: urls.first,
            backupUrl: urls.skip(1).toList(),
          ),
        );
      }
      if (audio.isEmpty) return fallback();
      final videos = <VideoItem>[];
      final formats = <int, FormatItem>{};
      for (final stream in (dash?['video'] ?? streams ?? []) as List) {
        if (stream is! Map) continue;
        final item = stream['dash_video'] ?? stream['dashVideo'] ?? stream;
        if (item is! Map) continue;
        final meta = stream['stream_info'] ?? stream['streamInfo'];
        final qn = safeToInt(meta?['quality'] ?? item['id']);
        if (qn == null || qn <= 0) continue;
        final urls = _urls(item, server);
        if (urls.isEmpty) continue;
        final codecid = safeToInt(
          item['codecid'] ?? item['codec_id'] ?? item['codecId'],
        );
        final codec = switch (codecid) {
          7 => 'avc1',
          12 => qn == VideoQuality.dolbyVision.code ? 'dvh1' : 'hev1',
          13 => 'av01',
          _ => null,
        };
        if (codec == null) continue;
        final quality = VideoQuality.fromCode(qn);
        final format = formats[qn] ??= _format(quality, codecs: []);
        if (format.codecs!.contains(codec)) continue;
        format.codecs!.add(codec);
        videos.add(
          VideoItem(
            id: qn,
            quality: quality,
            baseUrl: urls.first,
            backupUrl: urls.skip(1).toList(),
            appAudio: audio,
            codecid: codecid,
            codecs: codec,
            width: safeToInt(item['width']),
            height: safeToInt(item['height']),
            bandWidth: safeToInt(item['bandwidth']),
            frameRate: (item['frame_rate'] ?? item['frameRate'])?.toString(),
          ),
        );
      }
      if (videos.isEmpty) return fallback();
      videos.sort((a, b) => b.id.compareTo(a.id));
      final qualities = formats.keys.toList()..sort((a, b) => b.compareTo(a));
      return PlayUrlModel.fromJson({
          'quality': videos.first.id,
          'timelength': safeToInt(info['timelength'] ?? info['timeLength']),
          'clip_info_list': info['clip_info_list'],
          'accept_quality': qualities,
        })
        ..supportFormats = [for (final qn in qualities) formats[qn]!]
        ..dash = Dash(video: videos, audio: audio);
    } on TypeError {
      return null;
    } on NoSuchMethodError {
      return null;
    }
  }
}
