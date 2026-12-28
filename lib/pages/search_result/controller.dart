import 'package:PiliPlus/http/pgc_roaming.dart';
import 'package:PiliPlus/http/pgc_search.dart';
import 'package:PiliPlus/models/common/search/search_type.dart';
import 'package:get/get.dart';

class SearchResultController extends GetxController {
  String keyword = Get.parameters['keyword'] ?? '';
  late final pgc = {
    SearchType.media_bangumi: PgcSearch(keyword, PgcRoaming.instance),
    SearchType.media_ft: PgcSearch(keyword, PgcRoaming.instance, movie: true),
  };

  final tabs = SearchType.actives;
  final count = List.filled(SearchType.values.length, -1).obs;

  RxInt toTopIndex = (-1).obs;

  @override
  void onClose() {
    toTopIndex.close();
    super.onClose();
  }
}
