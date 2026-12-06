import 'dart:async';

import 'package:firebase_core/firebase_core.dart';

import 'service_exception.dart';

/// Shared error handling for the Firestore services.
class FirestoreGuard {
  FirestoreGuard._();

  /// How long a write may take before the user is told to check their
  /// connection, instead of the screen waiting forever.
  static const Duration timeout = Duration(seconds: 15);

  /// Runs a Firestore call and turns its errors into [ServiceException]s.
  static Future<T> run<T>(Future<T> Function() action) async {
    try {
      return await action().timeout(timeout);
    } on FirebaseException catch (error) {
      throw ServiceException(messageFor(error));
    } on TimeoutException {
      throw const ServiceException(
        'The server is taking too long to respond. '
        'Check your internet connection and try again.',
      );
    }
  }

  /// Passes data through and turns stream errors into [ServiceException]s.
  static Stream<T> stream<T>(Stream<T> source) {
    return source.transform(
      StreamTransformer<T, T>.fromHandlers(
        handleError: (error, stackTrace, sink) {
          final message = error is FirebaseException
              ? messageFor(error, reading: true)
              : 'Could not load data. Check your connection and try again.';
          sink.addError(ServiceException(message), stackTrace);
        },
      ),
    );
  }

  /// A readable message for common Firestore error codes. [reading] is true
  /// for errors while loading, false for errors while saving or deleting.
  static String messageFor(FirebaseException error, {bool reading = false}) {
    switch (error.code) {
      case 'permission-denied':
        return reading
            ? 'The database refused access. Check the Firestore security rules.'
            : 'You do not have permission to do that. '
                  'Only the admin who created an item can change it.';
      case 'unavailable':
      case 'deadline-exceeded':
        return 'The database cannot be reached right now. '
            'Check your internet connection and try again.';
      case 'not-found':
        return 'That item no longer exists.';
      case 'unauthenticated':
        return 'Your session has expired. Please sign in again.';
      default:
        return 'Something went wrong (${error.code}). Please try again.';
    }
  }
}
