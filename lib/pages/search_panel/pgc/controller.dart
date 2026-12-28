import 'package:PiliPlus/http/loading_state.dart';
import 'package:PiliPlus/http/pgc_search.dart';
import 'package:PiliPlus/models/search/result.dart';
import 'package:PiliPlus/pages/search_panel/controller.dart';

class SearchPgcController
    extends SearchPanelController<SearchPgcData, SearchPgcItemModel> {
  SearchPgcController({
    required super.keyword,
    required super.searchType,
    required super.tag,
  });

  int _domesticPages = 1;

  @override
  Future<LoadingState<SearchPgcData>> customGetData() async {
    final controller = searchResultController;
    final search = controller?.pgc[searchType];
    if (controller == null || search == null || !search.enabled) {
      return super.customGetData();
    }
    final previous = page == 1 ? null : loadingState.value.dataOrNull;
    final firstPage = page;
    while (true) {
      final regions = search.page(page);
      final result = page > _domesticPages
          ? Success(SearchPgcData(pages: _domesticPages, list: []))
          : await super.customGetData();
      if (result is! Success<SearchPgcData>) return result;
      final data = result.response;
      _domesticPages = data.lastPage(page);
      PgcSearch.merge(data, await regions, page: page, previous: previous);
      if (isClosed || previous == null) return result;
      final end = page >= (data.pages ?? page);
      if (!end && data.list?.isEmpty == true && page - firstPage < 2) {
        page++;
        continue;
      }
      final loaded = previous.length + (data.list?.length ?? 0);
      if (end || loaded > controller.count[searchType.index]) {
        controller.count[searchType.index] = loaded;
      }
      return result;
    }
  }

  @override
  Future<void> onRefresh() {
    if (isLoading) return Future.value();
    _domesticPages = 1;
    searchResultController?.pgc[searchType]?.reset();
    return super.onRefresh();
  }
}
