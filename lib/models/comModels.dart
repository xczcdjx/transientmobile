/*class PageModelEntity{
  int pageNo;
  int pageSize;
  int total;
  PageModelEntity({this.pageNo=1,this.pageSize=10,this.total=0});
}*/
class PageRes<T> {
  int pageNo;
  int pageSize;
  int total;
  T records;

  PageRes({
    required this.pageNo,
    required this.pageSize,
    required this.total,
    required this.records,
  });

  /// fromJson 需要传入解析 T 的方法
  factory PageRes.fromJson(
    Map<String, dynamic> json,
    T Function(dynamic json) fromJsonT,
  ) {
    return PageRes<T>(
      pageNo: json['pageNo'] ?? 1,
      pageSize: json['pageSize'] ?? 10,
      total: json['total'] ?? 0,
      records: fromJsonT(json['records']),
    );
  }

  /// 传入单条记录的解析方法，返回整个分页对象的解析方法。
  static PageRes<List<R>> Function(Map<String, dynamic> json) decoder<R>(
    R Function(Map<String, dynamic> json) itemFromJson,
  ) {
    return (json) => PageRes<List<R>>.fromJson(
          json,
          (records) => _decodeList(records, itemFromJson),
        );
  }

  Map<String, dynamic> toJson(
    dynamic Function(T value) toJsonT,
  ) {
    return {
      'pageNo': pageNo,
      'pageSize': pageSize,
      'total': total,
      'records': toJsonT(records),
    };
  }
}

class BaseRes<T> {
  const BaseRes({required this.code, required this.message, this.data});

  final int code;
  final String message;
  final T? data;

  bool get ok => code == 200;

  factory BaseRes.fromJson(
    Map<String, dynamic> json,
    T Function(Object? json) dataFromJson,
  ) {
    final rawData = json['data'];

    return BaseRes<T>(
      code: json['code'] as int? ?? -1,
      message: (json['msg'] ?? json['message'])?.toString() ?? '',
      data:
          json['code'] != 200 || rawData == null ? null : dataFromJson(rawData),
    );
  }

  static BaseRes<R> Function(Object? json) decoder<R>(
    R Function(Map<String, dynamic> json) dataFromJson,
  ) {
    return (json) {
      return BaseRes<R>.fromJson(
        json as Map<String, dynamic>,
        (data) => dataFromJson(data as Map<String, dynamic>),
      );
    };
  }

  static BaseRes<List<R>> Function(Object? json) listDecoder<R>(
    R Function(Map<String, dynamic> json) dataFromJson,
  ) {
    return (json) => BaseRes<List<R>>.fromJson(
          json as Map<String, dynamic>,
          (data) => _decodeList(data, dataFromJson),
        );
  }

  static BaseRes<void> Function(Object? json) get voidDecoder {
    return (json) {
      final map = json as Map<String, dynamic>;

      return BaseRes<void>(
        code: map['code'] as int? ?? -1,
        message: (map['msg'] ?? map['message'])?.toString() ?? '',
      );
    };
  }
}

List<R> _decodeList<R>(
  Object? data,
  R Function(Map<String, dynamic> json) itemFromJson,
) {
  if (data is! List) {
    throw const FormatException('Expected response data to be a list.');
  }
  return data.map((item) {
    if (item is! Map) {
      throw const FormatException('Expected each list item to be an object.');
    }
    return itemFromJson(Map<String, dynamic>.from(item));
  }).toList(growable: false);
}
