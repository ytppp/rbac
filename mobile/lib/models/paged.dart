/// 后端列表统一返回 `{ items, meta: { page, per_page, total, total_pages } }`
class Paged<T> {
  const Paged({
    required this.items,
    required this.page,
    required this.perPage,
    required this.total,
    required this.totalPages,
  });

  final List<T> items;
  final int page;
  final int perPage;
  final int total;
  final int totalPages;

  bool get hasMore => page < totalPages;

  const Paged.empty()
      : items = const [],
        page = 1,
        perPage = 20,
        total = 0,
        totalPages = 0;

  factory Paged.fromJson(
    Map<String, dynamic> json,
    T Function(Map<String, dynamic>) parse,
  ) {
    final meta = (json['meta'] as Map?)?.cast<String, dynamic>() ?? const {};
    final rawItems = (json['items'] as List?) ?? const [];

    return Paged<T>(
      items: rawItems
          .whereType<Map>()
          .map((item) => parse(item.cast<String, dynamic>()))
          .toList(),
      page: (meta['page'] as num?)?.toInt() ?? 1,
      perPage: (meta['per_page'] as num?)?.toInt() ?? 20,
      total: (meta['total'] as num?)?.toInt() ?? 0,
      totalPages: (meta['total_pages'] as num?)?.toInt() ?? 0,
    );
  }

  Paged<T> append(Paged<T> next) {
    return Paged<T>(
      items: [...items, ...next.items],
      page: next.page,
      perPage: next.perPage,
      total: next.total,
      totalPages: next.totalPages,
    );
  }
}
