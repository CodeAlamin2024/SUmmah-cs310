import 'package:url_launcher/url_launcher.dart';

abstract class LinkService {
  Future<bool> open(Uri uri);
}

class UrlLauncherLinkService implements LinkService {
  @override
  Future<bool> open(Uri uri) async {
    try {
      return await launchUrl(uri, mode: LaunchMode.externalApplication);
    } on Object {
      return false;
    }
  }
}
