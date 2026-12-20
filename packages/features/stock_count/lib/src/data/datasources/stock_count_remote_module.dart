import 'package:injectable/injectable.dart';
import 'package:network/network.dart';

import 'stock_count_remote_data_source.dart';

@module
abstract class StockCountRemoteModule {
  @lazySingleton
  StockCountRemoteDataSource provideStockCountRemoteDataSource(Dio dio) =>
      StockCountRemoteDataSource(dio);
}
