import 'dart:async';

import 'package:juanjuan/application.dart';
import 'package:juanjuan/bootstrap.dart';
import 'package:juanjuan/common/common.dart';
import 'package:juanjuan/pages/error.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

void main() {
  runZonedGuarded(
    () async {
      WidgetsFlutterBinding.ensureInitialized();
      addAppLicenses();
      FlutterError.onError = (details) {
        debugPrint('exception: ${details.exception} stack: ${details.stack}');
      };
      try {
        final container = await bootstrap();
        runApp(
          UncontrolledProviderScope(
            container: container,
            child: const Application(),
          ),
        );
      } catch (error, stack) {
        runApp(InitErrorApp(error: error, stack: stack));
      }
    },
    (error, stack) {
      FlutterError.reportError(
        FlutterErrorDetails(exception: error, stack: stack),
      );
    },
  );
}
