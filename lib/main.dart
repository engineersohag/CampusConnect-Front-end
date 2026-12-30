import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'app.dart';
import 'core/config.dart';
import 'data/api_client.dart';
import 'data/repositories.dart';
import 'data/sample/sample_backend.dart';
import 'features/ads/ads.dart';
import 'state/session.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  LicenseRegistry.addLicense(() async* {
    yield LicenseEntryWithLineBreaks(['Anek Bangla'], await rootBundle.loadString('assets/fonts/OFL.txt'));
  });
  // The only place that chooses between sample data and the live Laravel API.
  final transport = AppConfig.useSample ? SampleBackend() : HttpTransport(AppConfig.apiBaseUrl);
  final session = Session(Repos(ApiClient(transport)));
  runApp(SutroApp(session: session));
  unawaited(session.boot());
  unawaited(AdService.start());
}
