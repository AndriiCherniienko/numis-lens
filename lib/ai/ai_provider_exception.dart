/// Failure of an AI provider call or of parsing its reply.
class OnlineIdentificationException implements Exception {
  const OnlineIdentificationException(this.message);

  final String message;

  @override
  String toString() => message;
}
