class AppResult<T> {
  final T? data;
  final String? error;

  const AppResult._({this.data, this.error});

  factory AppResult.ok(T data) => AppResult._(data: data);
  factory AppResult.fail(String error) => AppResult._(error: error);

  bool get isOk => error == null;
  bool get isFail => error != null;

  R fold<R>(R Function(T data) onOk, R Function(String error) onFail) {
    return isOk ? onOk(data as T) : onFail(error!);
  }
}
