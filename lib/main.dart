import 'package:flutter/material.dart';

import 'app.dart';
import 'services/collection_repository.dart';
import 'services/local_store.dart';
import 'state/app_state.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final state = AppState(CollectionRepository(), LocalStore());
  runApp(NumisLensApp(state: state));
  await state.init();
}
