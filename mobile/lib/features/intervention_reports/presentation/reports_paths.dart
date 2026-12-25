abstract final class ReportsPaths {
  static const create = '/reports/new';

  static String detail(String id) => '/reports/$id';
  static String edit(String id) => '/reports/$id/edit';
}
