import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:newapp/core/network/network_service.dart';
import 'package:newapp/core/sync/sync_service.dart';
import 'package:newapp/data/local/app_database.dart';
import 'package:newapp/data/local/category_local_source.dart';
import 'package:newapp/data/local/drift_category_local_source.dart';
import 'package:newapp/data/local/hive_category_local_source.dart';
import 'package:newapp/data/remote/category_remote_source.dart';
import 'package:newapp/presentation/controllers/category_controller.dart';
import 'package:newapp/presentation/screens/category_screen.dart';
import 'package:newapp/presentation/widgets/global_connection_banner.dart';

const bool useHiveStorage = false;

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Hive.initFlutter();
  await Hive.openBox('categoriesBox');

  final NetworkService networkService = Get.put(NetworkService());

  // ignore: dead_code
  final CategoryLocalSource localSource = useHiveStorage
      ? HiveCategoryLocalSource(Hive.box('categoriesBox'))
      : DriftCategoryLocalSource(AppDatabase());
  Get.put<CategoryLocalSource>(localSource);

  final CategoryRemoteSource remoteSource =
      Get.put<CategoryRemoteSource>(HttpCategoryRemoteSource());

  final SyncService syncService = Get.put(
    SyncService(
      localSource: localSource,
      remoteSource: remoteSource,
      networkService: networkService,
    ),
  );

  Get.put(
    CategoryController(
      localSource: localSource,
      syncService: syncService,
      networkService: networkService,
    ),
  );

  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return GetMaterialApp(
      title: 'Offline-First Categories',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        primarySwatch: Colors.indigo,
      ),
      home: const CategoryScreen(),
      builder: (ctx, child) => GlobalConnectionBanner(
        child: child ?? const SizedBox.shrink(),
      ),
    );
  }
}
