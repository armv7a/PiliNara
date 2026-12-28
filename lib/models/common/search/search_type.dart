// ignore_for_file: constant_identifier_names
import 'package:PiliPlus/http/api.dart';
import 'package:PiliPlus/models/common/enum_with_label.dart';

enum SearchType implements EnumWithLabel {
  all('综合', api: Api.searchAll),
  media_bangumi('番剧'),
  media_ft('影视'),
  live_room('直播间'),
  bili_user('用户'),
  article('专栏'),
  video('视频'),
  ;

  @override
  final String label;
  final String api;
  const SearchType(this.label, {this.api = Api.searchByType});

  static const List<SearchType> actives = [
    .all,
    .media_bangumi,
    .media_ft,
    .live_room,
    .bili_user,
    .article,
  ];
}
