/// A failure from a service, with a message that can be shown to the user
/// as it is ("Incorrect email or password.", "Check your connection...").
///
/// Services turn Firebase, network and timeout errors into this type, so
/// providers and screens never deal with Firebase exceptions directly.
class ServiceException implements Exception {
  const ServiceException(this.message);

  final String message;

  @override
  String toString() => message;
}

class WriteQueuedException extends ServiceException {
  const WriteQueuedException()
    : super(
        'No answer from the server yet. Your change is saved on this device '
        'and will be sent when you are online.',
      );
}

/// A readable message for any error that reaches a provider or screen.
String describeError(Object error) {
  if (error is ServiceException) return error.message;
  return 'Something went wrong. Please try again.';
}
