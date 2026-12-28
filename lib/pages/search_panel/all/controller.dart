import 'package:PiliPlus/http/loading_state.dart';
import 'package:PiliPlus/http/pgc_search.dart';
import 'package:PiliPlus/models/search/result.dart';
import 'package:PiliPlus/models/search/search_esports.dart';
import 'package:PiliPlus/pages/search_panel/video/controller.dart';

class SearchAllController extends SearchVideoController with SearchVideoMixin {
  SearchAllController({
    required super.keyword,
    required super.searchType,
    required super.tag,
  });

  List<SearchUser>? searchUser;
  List<SearchPgcItemModel>? searchMedia;
  List<SearchActivity>? searchActivity;
  SearchEsports? searchEsports;

  @override
  bool customHandleResponse(bool isRefresh, Success<SearchVideoData> response) {
    final res = response.response;
    if (isRefresh) {
      searchUser = res.searchUser;
      searchMedia = res.searchMedia;
      if (searchType_ == .all) _addPgc(res);
      searchType_ = .video;
      searchActivity = res.searchActivity;
      searchEsports = res.searchEsports;
    }
    return super.customHandleResponse(isRefresh, response);
  }

  @override
  late var searchType_ = searchType;
  int _revision = 0;

  Future<void> _addPgc(SearchVideoData data) async {
    final controller = searchResultController;
    if (controller == null) return;
    final revision = _revision;
    final results = await Future.wait(
      controller.pgc.values.map((search) => search.page(1)),
    );
    final regions = results.expand((group) => group).toList();
    if (isClosed || revision != _revision || regions.isEmpty) return;
    final merged = SearchPgcData(list: data.searchMedia);
    PgcSearch.merge(merged, regions);
    searchMedia = merged.list;
    loadingState.refresh();
  }

  void _computeActualSearchType() {
    if (order.isNotEmpty ||
        videoDurationType != .all ||
        videoZoneType != .all ||
        pubBegin != null ||
        pubEnd != null) {
      searchType_ = .video;
      return;
    }
    searchType_ = .all;
  }

  @override
  Future<void> onRefresh() {
    _computeActualSearchType();
    _revision++;
    for (final search
        in searchResultController?.pgc.values ?? const <PgcSearch>[]) {
      search.reset();
    }
    searchUser = null;
    searchMedia = null;
    searchActivity = null;
    searchEsports = null;
    return super.onRefresh();
  }
}
