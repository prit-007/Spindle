library;

export 'src/app.dart';

import 'package:flutter/widgets.dart';

import 'package:app_ui/src/app.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const MusicPlayerApp());
}
