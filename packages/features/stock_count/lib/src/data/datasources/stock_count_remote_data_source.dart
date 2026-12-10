import 'package:network/network.dart';

import '../models/stock_count_session_dto.dart';
import '../models/stock_count_session_request.dart';

part 'stock_count_remote_data_source.g.dart';

@RestApi()
abstract class StockCountRemoteDataSource {
  factory StockCountRemoteDataSource(Dio dio, {String baseUrl}) =
      _StockCountRemoteDataSource;

  @GET('/api/stock-counts')
  Future<List<StockCountSessionDto>> list({@Query('since') int? since});

  @POST('/api/stock-counts')
  Future<StockCountSessionDto> create(@Body() StockCountSessionRequest body);

  @PUT('/api/stock-counts/{id}')
  Future<StockCountSessionDto> update(
    @Path('id') String id,
    @Body() StockCountSessionRequest body,
    @Header('X-Expected-Rev') int? expectedRev,
  );

  @DELETE('/api/stock-counts/{id}')
  Future<void> delete(
    @Path('id') String id,
    @Header('X-Expected-Rev') int? expectedRev,
  );
}
